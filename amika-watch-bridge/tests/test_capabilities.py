"""GET /debug lists the optional endpoints this Bridge has, read from its real routes (phone-wiring: the iPhone
hides Export My Data until the Bridge has GET /export). /health stays as the red team pinned it."""
from bridge.ops import CAPABILITY_ROUTES, capabilities


def test_debug_lists_a_capability_only_for_a_registered_route(client, auth):
    body = client.get("/debug", headers=auth).json()
    has_export = any(getattr(route, "path", None) == "/export" for route in client.app.routes)
    assert ("export" in body["capabilities"]) == has_export
    assert "capabilities" not in client.get("/health").json()


def test_capability_appears_when_the_route_is_registered(client, auth):
    assert CAPABILITY_ROUTES["export"] == "/export"
    before = capabilities(client.app)

    @client.app.get("/export")
    async def export():  # stands in for bridge-ops' endpoint
        return {}

    assert capabilities(client.app) == sorted(set(before) | {"export"})
    assert "export" in client.get("/debug", headers=auth).json()["capabilities"]
