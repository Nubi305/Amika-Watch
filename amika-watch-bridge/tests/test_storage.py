from datetime import datetime, timedelta

from bridge.storage import Storage, StoreSpec

NOW = datetime(2026, 12, 2, 3, 0)


def notes_store(name="notes"):
    def purge(conn, now):
        return conn.execute(f"DELETE FROM {name} WHERE at < ?", ((now - timedelta(days=1)).isoformat(),)).rowcount

    def wipe(conn):
        return conn.execute(f"DELETE FROM {name}").rowcount

    return StoreSpec(name, f"CREATE TABLE IF NOT EXISTS {name} (id INTEGER PRIMARY KEY, at TEXT)", purge, wipe)


def test_purge_and_wipe_reach_every_registered_store(tmp_path):
    storage = Storage(tmp_path / "bridge.db")
    storage.register(notes_store("a"))
    storage.register(notes_store("b"))
    for table in ("a", "b"):
        storage.execute(f"INSERT INTO {table} (at) VALUES (?)", ((NOW - timedelta(days=2)).isoformat(),))
        storage.execute(f"INSERT INTO {table} (at) VALUES (?)", (NOW.isoformat(),))
    assert storage.purge_all(NOW) == {"a": 1, "b": 1}
    assert storage.wipe_all() == {"a": 1, "b": 1}
    assert storage.store_names == ["a", "b"]
    assert storage.query("SELECT COUNT(*) AS n FROM a")[0]["n"] == 0
    storage.close()


def test_memory_storage_for_tests():
    storage = Storage(None)
    storage.register(notes_store())
    storage.execute("INSERT INTO notes (at) VALUES (?)", (NOW.isoformat(),))
    assert storage.query("SELECT COUNT(*) AS n FROM notes")[0]["n"] == 1


def test_features_register_through_the_context(settings, log_dir):
    import sys
    import types

    from bridge.app import create_app
    from bridge.logging_setup import setup_logging

    module = types.ModuleType("bridge_test_feature")
    seen = {}

    def register(app, ctx):
        seen["ctx"] = ctx

        @app.get("/feature-probe", dependencies=ctx.authed)
        async def probe():
            return {"stores": ctx.storage.store_names, "opt_in": ctx.state["health_opt_in"]}

    module.register = register
    sys.modules["bridge_test_feature"] = module
    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), storage=Storage(None),
                     features=["bridge_test_feature"])
    from fastapi.testclient import TestClient

    client = TestClient(app)
    assert client.get("/feature-probe").status_code == 401
    assert client.get("/feature-probe", headers={"X-API-Key": settings.api_key}).json() == {"stores": [], "opt_in": False}
    assert seen["ctx"].settings is settings
