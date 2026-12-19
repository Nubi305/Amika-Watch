import asc_certs


def cert(cid, ctype, name):
    return {"id": cid, "attributes": {"certificateType": ctype, "name": name, "displayName": name,
                                      "expirationDate": "2027-12-19T00:00:00.000+0000"}}


CERTS = [cert("a", "DEVELOPMENT", "Apple Development: Created via API (TEAM)"),
         cert("b", "IOS_DEVELOPMENT", "iOS Development: Created via API (TEAM)"),
         cert("c", "DEVELOPMENT", "Apple Development: Their Own Mac"),
         cert("d", "DISTRIBUTION", "Apple Distribution: Created via API (TEAM)"),
         cert("e", "IOS_DISTRIBUTION", "iOS Distribution: Team")]


def test_listing_revokes_nothing_and_prints_no_ids():
    deleted = []
    lines = asc_certs.run(lambda p: {"data": CERTS}, deleted.append, revoke=False)
    assert deleted == [] and "5 certificate(s)" in lines[0]
    assert "2 of them were made by CI runs; nothing revoked" in lines[-1]
    assert not any(f"/{c['id']}" in l or l.endswith(f" {c['id']}") for c in CERTS for l in lines)
    assert not any("Their Own Mac" in l or "Team" in l for l in lines)   # no certificate names in public logs


def test_revoke_takes_only_ci_made_development_certificates():
    deleted = []
    lines = asc_certs.run(lambda p: {"data": CERTS}, deleted.append, revoke=True)
    assert deleted == ["/v1/certificates/a", "/v1/certificates/b"]   # never their own Mac's, never a distribution one
    assert "revoked 2" in lines[-1]


def test_the_upload_job_lists_always_and_revokes_only_when_asked():
    import yaml
    from pathlib import Path
    root = Path(__file__).resolve().parents[2]
    flow = yaml.safe_load((root / ".github/workflows/testflight.yml").read_text())
    on = flow.get("on", flow.get(True))
    choice = on["workflow_dispatch"]["inputs"]["revoke_ci_dev_certs"]
    assert choice["default"] == "no" and choice["options"] == ["no", "yes"]
    steps = flow["jobs"]["upload"]["steps"]
    names = [s.get("name", "") for s in steps]
    certs = [s for s in steps if "asc_certs.py" in s.get("run", "")]
    assert len(certs) == 1 and "--revoke-ci" in certs[0]["run"] and "revoke_ci_dev_certs" in certs[0]["run"]
    archive = next(i for i, n in enumerate(names) if "Archive, sign in the cloud" in n)
    assert steps.index(certs[0]) < archive
