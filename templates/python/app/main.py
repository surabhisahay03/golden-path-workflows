from fastapi import FastAPI

app = FastAPI(title="service")


@app.get("/healthz")
def health() -> dict[str, str]:
    return {"status": "ok"}
