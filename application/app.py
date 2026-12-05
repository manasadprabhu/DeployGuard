
from flask import Flask, render_template, request
from database import init_db, save_complaint

app = Flask(__name__)

# Initialize database
init_db()
@app.route("/health")
def health():
    return {"status": "healthy"}, 200

@app.route("/")
def home():
    return render_template("index.html")


@app.route("/submit-complaint", methods=["POST"])
def submit_complaint():

    name = request.form.get("name")
    category = request.form.get("category")
    location = request.form.get("location")
    description = request.form.get("description")

    # Save complaint in SQLite database
    save_complaint(name, category, location, description)

    return render_template(
        "success.html",
        name=name,
        category=category,
        location=location,
        description=description
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
