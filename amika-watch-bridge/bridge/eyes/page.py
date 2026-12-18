"""web.read: a page's main text, as untrusted data, size-capped (untrusted.page_text)."""
from __future__ import annotations

from . import htmltext, untrusted
from .fetch import Blocked, Fetcher, FetchFailed
from .tool import Item, Result


class Reader:
    def __init__(self, fetcher: Fetcher):
        self.fetcher = fetcher

    async def read(self, args: dict) -> Result:
        url = untrusted.safe_url(args.get("url"))
        if not url:
            return Result("web.read", False, "That isn't a web link I can open.", error="bad_url")
        try:
            page = await self.fetcher.get(url)
        except Blocked:
            return Result("web.read", False, "I won't open that one: it points inside your own network.", error="blocked")
        except FetchFailed:
            return Result("web.read", False, "I couldn't open that page.", error="fetch_failed")
        if page.status >= 400:
            return Result("web.read", False, f"That page didn't open (error {page.status}).", error="http_error")
        if page.content_type == "text/plain":
            title, paras = "", [p for p in page.text.split("\n\n") if p.strip()]
        else:
            title, paras = htmltext.main_text(page.text)
        text = untrusted.page_text(paras, int(args.get("max_chars", untrusted.PAGE_MAX)))
        if not text:
            return Result("web.read", False, "I opened it, but there's no text on it I can read.", error="empty")
        shown_title = untrusted.clean(title, untrusted.TITLE_MAX) or page.url
        item = Item(title=shown_title, url=untrusted.safe_url(page.url), source="web")
        said = f'Here\'s what "{shown_title}" says.' if shown_title != untrusted.WITHHELD else "Here's what that page says."
        return Result("web.read", True, said, items=[item], text=text, done=True)
