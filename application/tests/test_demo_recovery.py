import os
import sys
import tempfile
import unittest
from unittest.mock import patch

application_directory = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, application_directory)

test_database = tempfile.TemporaryDirectory()
os.environ["DB_PATH"] = os.path.join(test_database.name, "civictrack.db")

import app as civictrack


class DemoRecoveryTests(unittest.TestCase):
    def setUp(self):
        civictrack.demo_failure.clear()
        civictrack.app.config["TESTING"] = True
        self.client = civictrack.app.test_client()

    def tearDown(self):
        civictrack.demo_failure.clear()

    def test_home_and_complaint_submission(self):
        home = self.client.get("/")
        self.assertEqual(home.status_code, 200)
        self.assertIn(b"CivicTrack", home.data)

        with patch.object(civictrack, "save_complaint") as save_complaint:
            response = self.client.post("/submit-complaint", data={
                "name": "Test Citizen",
                "category": "Damaged Roads",
                "location": "Test Location",
                "description": "Test complaint",
            })
            self.assertEqual(response.status_code, 200)
            self.assertIn(b"Complaint Submitted Successfully", response.data)
            save_complaint.assert_called_once_with(
                "Test Citizen", "Damaged Roads", "Test Location", "Test complaint"
            )

    def test_failure_makes_application_unhealthy_until_restart(self):
        with patch.object(civictrack, "demo_enabled", True):
            failure = self.client.post("/demo/failure")
            self.assertEqual(failure.status_code, 503)
            self.assertEqual(self.client.get("/health").status_code, 503)
            self.assertEqual(self.client.get("/").status_code, 503)

            civictrack.demo_failure.clear()
            self.assertEqual(self.client.get("/health").status_code, 200)

    def test_demo_failure_control_is_disabled_by_default(self):
        with patch.object(civictrack, "demo_enabled", False):
            self.assertEqual(self.client.post("/demo/failure").status_code, 404)
            self.assertEqual(self.client.get("/health").status_code, 200)


if __name__ == "__main__":
    unittest.main()
