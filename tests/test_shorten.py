import re


def shorten(client, url):
    return client.post("/shorten", json={"url": url})


def test_shorten_returns_code(client):
    r = shorten(client, "https://example.com/a")
    assert r.status_code == 201
    body = r.json()
    assert re.fullmatch(r"[A-Za-z0-9]{6}", body["code"])
    assert body["url"] == "https://example.com/a"


def test_rejects_non_http_urls(client):
    for bad in ["not a url", "ftp://example.com", "javascript:alert(1)"]:
        assert shorten(client, bad).status_code == 422, bad


def test_known_code_redirects(client):
    code = shorten(client, "https://example.com/b").json()["code"]
    r = client.get(f"/{code}")
    assert r.status_code == 307
    assert r.headers["location"] == "https://example.com/b"


def test_unknown_code_is_404(client):
    assert client.get("/nope00").status_code == 404
