
import sqlite3

conn = sqlite3.connect("application/civictrack.db")
cursor = conn.cursor()

cursor.execute("SELECT * FROM complaints")

complaints = cursor.fetchall()

for complaint in complaints:
    print(complaint)

conn.close()
