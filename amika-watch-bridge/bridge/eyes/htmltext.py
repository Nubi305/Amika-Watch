"""HTML to text with the standard library only (no new dependency): a small tree, then a readability-style pick of
the main text.

`parse(html)` builds a light tree of elements (tag, attributes, children, text). `main_text(html)` drops what is
never the article (script, style, nav, header, footer, aside, form, hidden elements), prefers <article> or <main>,
and otherwise scores each block container by its paragraph text, less what sits inside links (link density), the way
Mozilla's Readability does in outline. `find_all` lets the site readers (social.py, search.py) pick marked elements.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from html.parser import HTMLParser
from typing import Callable, Iterator, Optional

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"}
DROP = {"script", "style", "noscript", "template", "svg", "nav", "header", "footer", "aside", "form", "iframe",
        "button", "select", "textarea", "canvas", "dialog"}
BLOCK = {"p", "div", "section", "article", "main", "li", "h1", "h2", "h3", "h4", "h5", "h6", "blockquote", "pre",
         "td", "th", "dd", "dt", "figcaption", "tr", "ul", "ol", "table", "body"}
_UNLIKELY = re.compile(r"comment|related|share|social|sidebar|sponsor|promo|advert|\bad-|cookie|banner|newsletter|"
                       r"subscribe|popup|modal|footer|masthead|menu|breadcrumb", re.I)
_SPACE = re.compile(r"\s+")
MAX_NODES = 60_000  # a hostile page's endless tags stop being read here


@dataclass
class Node:
    tag: str
    attrs: dict[str, str] = field(default_factory=dict)
    children: list["Node | str"] = field(default_factory=list)
    parent: Optional["Node"] = None

    def text(self, skip: frozenset[str] = frozenset()) -> str:
        parts: list[str] = []
        self._collect(parts, skip)
        return _SPACE.sub(" ", " ".join(parts)).strip()

    def _collect(self, parts: list[str], skip: frozenset[str]) -> None:
        for child in self.children:
            if isinstance(child, str):
                parts.append(child)
            elif child.tag not in skip and not hidden(child):
                child._collect(parts, skip)

    def iter(self) -> Iterator["Node"]:
        stack = [self]
        while stack:
            node = stack.pop()
            yield node
            stack.extend(reversed([c for c in node.children if isinstance(c, Node)]))

    def get(self, name: str) -> str:
        return self.attrs.get(name, "") or ""


def hidden(node: Node) -> bool:
    style = node.get("style").replace(" ", "").lower()
    return ("hidden" in node.attrs or node.get("aria-hidden") == "true" or "display:none" in style
            or "visibility:hidden" in style or "font-size:0" in style)


class _Builder(HTMLParser):
    def __init__(self, xml: bool = False) -> None:
        super().__init__(convert_charrefs=True)
        self.void = frozenset() if xml else VOID  # RSS's <link> holds text
        self.root = Node("document")
        self.cur = self.root
        self.count = 0

    def handle_starttag(self, tag, attrs):
        if self.count >= MAX_NODES:
            return
        self.count += 1
        node = Node(tag, {k: (v or "") for k, v in attrs}, parent=self.cur)
        self.cur.children.append(node)
        if tag not in self.void:
            self.cur = node

    def handle_startendtag(self, tag, attrs):
        if self.count >= MAX_NODES:
            return
        self.count += 1
        self.cur.children.append(Node(tag, {k: (v or "") for k, v in attrs}, parent=self.cur))

    def handle_endtag(self, tag):
        node = self.cur
        while node is not self.root and node.tag != tag:
            node = node.parent  # type: ignore[assignment]
        if node is not self.root:
            self.cur = node.parent  # type: ignore[assignment]

    def handle_data(self, data):
        if data and self.count < MAX_NODES:
            self.cur.children.append(data)

    def unknown_decl(self, data):
        if data.startswith("CDATA[") and self.count < MAX_NODES:  # RSS wraps titles and descriptions in CDATA
            self.cur.children.append(data[len("CDATA["):])


def parse(html: str, xml: bool = False) -> Node:
    """A light tree. `xml`: no void elements (feeds), still no entity expansion or external fetches (HTMLParser
    knows only HTML's named entities, so an XML bomb is just text)."""
    builder = _Builder(xml)
    builder.feed(html)
    builder.close()
    return builder.root


def find_all(root: Node, test: Callable[[Node], bool]) -> list[Node]:
    return [n for n in root.iter() if n is not root and test(n)]


def title(root: Node) -> str:
    for node in root.iter():
        if node.tag == "meta" and node.get("property") == "og:title" and node.get("content"):
            return node.get("content").strip()
    for node in root.iter():
        if node.tag == "title":
            return node.text()
    return ""


def _paragraphs(node: Node) -> list[str]:
    """The block texts under `node`, in order, without the dropped parts."""
    out: list[str] = []

    def walk(n: Node, buf: list[str]) -> None:
        for child in n.children:
            if isinstance(child, str):
                buf.append(child)
                continue
            if child.tag in DROP or hidden(child) or _UNLIKELY.search(child.get("class") + " " + child.get("id")):
                continue
            if child.tag in BLOCK:
                flush(buf)
                walk(child, buf)
                flush(buf)
            elif child.tag == "br":
                flush(buf)
            else:
                walk(child, buf)

    def flush(buf: list[str]) -> None:
        text = _SPACE.sub(" ", "".join(buf)).strip()
        buf.clear()
        if text:
            out.append(text)

    buf: list[str] = []
    walk(node, buf)
    flush(buf)
    return out


def _link_density(node: Node) -> float:
    total = len(node.text(frozenset(DROP)))
    if not total:
        return 1.0
    linked = sum(len(a.text()) for a in node.iter() if a.tag == "a")
    return linked / total


def _score(node: Node) -> float:
    score = 0.0
    for child in node.children:
        if isinstance(child, Node) and child.tag in ("p", "pre", "blockquote") and not hidden(child):
            text = child.text(frozenset(DROP))
            if len(text) >= 25:
                score += 1 + min(len(text) / 100, 3) + text.count(",")
    return score * (1 - _link_density(node))


def main_text(html: str) -> tuple[str, list[str]]:
    """(the page's title, its main text as paragraphs)."""
    root = parse(html)
    page_title = title(root)
    candidates = [n for n in root.iter() if n.tag in ("article", "main") and not hidden(n)]
    best: Optional[Node] = max(candidates, key=lambda n: len(n.text(frozenset(DROP))), default=None)
    if best is None or len(best.text(frozenset(DROP))) < 140:
        scored = [(s, n) for n in root.iter() if n.tag in ("div", "section", "td", "body") for s in (_score(n),) if s > 0]
        best = max(scored, key=lambda pair: pair[0])[1] if scored else None
    if best is None:
        body = next((n for n in root.iter() if n.tag == "body"), root)
        best = body
    paras = [p for p in _paragraphs(best) if len(p) >= 2]
    return page_title, paras
