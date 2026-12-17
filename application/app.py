
import os
from threading import Event

from flask import Flask, abort, render_template, request
from database import init_db, save_complaint

app = Flask(__name__)
demo_enabled = os.environ.get("DEPLOYGUARD_DEMO_ENABLED", "").strip().lower() == "true"
demo_failure = Event()

init_db()


@app.before_request
def return_unavailable_during_demo_failure():
    if demo_failure.is_set():
        return {"status": "unavailable"}, 503, {"Retry-After": "5"}


@app.route("/health")
def health():
    return {"status": "healthy"}, 200


@app.route("/")
def home():
    return render_template("index.html", demo_enabled=demo_enabled)


@app.route("/demo/failure", methods=["POST"])
def trigger_demo_failure():
    if not demo_enabled:
        abort(404)

    demo_failure.set()
    return {"status": "unavailable"}, 503, {"Retry-After": "5"}


@app.route("/submit-complaint", methods=["POST"])
def submit_complaint():
    name = request.form.get("name")
    category = request.form.get("category")
    location = request.form.get("location")
    description = request.form.get("description")

    save_complaint(name, category, location, description)

    return render_template(
        "success.html",
        name=name,
        category=category,
        location=location,
        description=description
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
