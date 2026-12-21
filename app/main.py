from fastapi import FastAPI

app = FastAPI(title="factory-demo")


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}
