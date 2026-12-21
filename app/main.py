import secrets
import string

from fastapi import FastAPI, HTTPException
from fastapi.responses import RedirectResponse
from pydantic import AnyHttpUrl, BaseModel

app = FastAPI(title="factory-demo")

ALPHABET = string.ascii_letters + string.digits
links: dict[str, str] = {}  # ponytail: in-memory per spec 001; swap for a DB when persistence is specced


class ShortenIn(BaseModel):
    url: AnyHttpUrl


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/shorten", status_code=201)
def shorten(body: ShortenIn) -> dict[str, str]:
    url = str(body.url)
    code = "".join(secrets.choice(ALPHABET) for _ in range(6))
    while code in links:
        code = "".join(secrets.choice(ALPHABET) for _ in range(6))
    links[code] = url
    return {"code": code, "url": url}


@app.get("/{code}")
def follow(code: str) -> RedirectResponse:
    if code not in links:
        raise HTTPException(404, "unknown code")
    return RedirectResponse(links[code], status_code=307)
