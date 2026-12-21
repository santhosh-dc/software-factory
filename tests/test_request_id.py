import re

HEX32 = re.compile(r"[0-9a-f]{32}")


def test_generates_id_when_missing(client):
    r = client.get("/health")
    assert HEX32.fullmatch(r.headers["x-request-id"])


def test_echoes_valid_incoming_id(client):
    r = client.get("/health", headers={"X-Request-ID": "abc-123"})
    assert r.headers["x-request-id"] == "abc-123"


def test_replaces_invalid_incoming_id(client):
    for bad in ["x" * 65, "has space", "semi;colon"]:
        r = client.get("/health", headers={"X-Request-ID": bad})
        assert HEX32.fullmatch(r.headers["x-request-id"]), bad
