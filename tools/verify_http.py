"""Verify TASK's HTTP API using isolated fictional test accounts.

Run with Python 3.11+: python tools/verify_http.py
Requires a running API. Creates three unique test accounts and their resources.
Reports assertion names and statuses without credentials or tokens.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timedelta, timezone
import json
import secrets
import sys
import urllib.error
import urllib.parse
import urllib.request


class VerificationError(Exception):
    """An assertion safe to include in the machine-readable report."""


class LiveCheck:
    def __init__(self, base_url: str):
        self.base_url = base_url.rstrip("/")
        self.checks: list[dict] = []
        self.http_requests = 0

    def assert_true(self, label: str, value: bool) -> None:
        self.checks.append({"check": label, "passed": bool(value)})
        if not value:
            raise VerificationError(label)

    def request(self, label: str, method: str, path: str, payload=None,
                token: str | None = None, expected: int = 200):
        headers = {"Accept": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        body = None
        if payload is not None:
            headers["Content-Type"] = "application/json"
            body = json.dumps(payload).encode("utf-8")
        request = urllib.request.Request(self.base_url + path, data=body,
                                         headers=headers, method=method)
        self.http_requests += 1
        try:
            with urllib.request.urlopen(request, timeout=15) as response:
                status, raw = response.status, response.read()
        except urllib.error.HTTPError as error:
            status, raw = error.code, error.read()
        except (urllib.error.URLError, TimeoutError):
            raise VerificationError(label + ": API unavailable or timed out") from None
        self.checks.append({"check": label, "passed": status == expected,
                            "expected_status": expected, "actual_status": status})
        if status != expected:
            raise VerificationError(f"{label}: expected HTTP {expected}, received {status}")
        try:
            data = json.loads(raw)
        except (json.JSONDecodeError, UnicodeDecodeError):
            raise VerificationError(label + ": response is not valid JSON") from None
        if expected < 400:
            self.assert_true(label + " has data envelope", "data" in data)
            return data["data"]
        return data

    def run(self):
        suffix = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S") + secrets.token_hex(3)
        label_prefix = "HTTP fixture " + suffix
        password = "HttpFixture2026!"
        self.request("unauthenticated profile denied", "GET", "/me", expected=401)
        tokens, users = {}, {}
        for role in ("client", "worker", "outsider"):
            payload = {
                "name": "HTTP Fixture " + role,
                "email": f"http-{role}-{suffix}@task.test",
                "password": password,
                "password_confirmation": password,
                "is_worker": role == "worker",
                "location": "Paris",
            }
            if role == "worker":
                payload.update(skills="Montage de meubles", bio="Profil fictif de vérification HTTP.")
            result = self.request("register " + role, "POST", "/auth/register", payload, expected=201)
            self.assert_true("register " + role + " returns token", bool(result.get("token")))
            tokens[role], users[role] = result["token"], result["user"]
            self.assert_true("register " + role + " hides credentials",
                             not {"password", "remember_token", "password_hash", "token"}.intersection(result["user"]))
        client, worker, outsider = (tokens[k] for k in ("client", "worker", "outsider"))
        self.request("incorrect password rejected", "POST", "/auth/login", {
            "email": users["client"]["email"], "password": "IncorrectFixturePassword!"}, expected=422)
        me = self.request("real bearer authentication", "GET", "/me", token=client)
        self.assert_true("bearer resolves exact fixture user", me["id"] == users["client"]["id"])
        self.request("profile admin escalation rejected", "PATCH", "/me", {"is_admin": True}, client, 422)
        self.request("ordinary user admin access denied", "GET", "/admin/overview", token=client, expected=403)

        task_payload = {
            "title": label_prefix + " meuble",
            "description": "Monter un meuble de démonstration dans le cadre du test HTTP.",
            "category": "Bricolage", "budget": 85, "location": "Paris",
            "deadline": (datetime.now(timezone.utc) + timedelta(days=7)).date().isoformat(),
            "status": "open",
        }
        draft = self.request("create private draft", "POST", "/tasks",
                             dict(task_payload, title=label_prefix + " brouillon", status="draft"), client, 201)
        self.request("other user cannot inspect draft", "GET", f"/tasks/{draft['id']}", token=worker, expected=404)
        task = self.request("client creates task", "POST", "/tasks", task_payload, client, 201)
        task_id = task["id"]
        self.request("other user cannot edit task", "PATCH", f"/tasks/{task_id}", {"title": "Unauthorized edit"}, outsider, 403)
        self.request("client without worker profile cannot offer", "POST", f"/tasks/{task_id}/offers",
                     {"amount": 75, "message": "Offre non autorisée"}, outsider, 403)
        before = self.request("no chat before confirmed match", "GET", "/conversations", token=worker)
        self.assert_true("new worker has no conversations", before == [])
        offer = self.request("worker submits offer", "POST", f"/tasks/{task_id}/offers",
                             {"amount": 75, "message": "Je peux réaliser cette tâche fictive."}, worker, 201)
        self.request("duplicate application rejected", "POST", f"/tasks/{task_id}/offers",
                     {"amount": 74, "message": "Deuxième candidature fictive"}, worker, 409)
        selected = self.request("client selects worker", "POST", f"/offers/{offer['id']}/accept", {}, client)
        conversation_id = selected["conversation_id"]
        self.assert_true("selection records exactly assigned worker",
                         selected["task"]["status"] == "assigned" and
                         selected["task"]["worker_id"] == users["worker"]["id"])
        self.request("same offer cannot be selected twice", "POST", f"/offers/{offer['id']}/accept", {}, client, 409)
        self.request("selected offer cannot be silently withdrawn", "DELETE", f"/offers/{offer['id']}", token=worker, expected=409)
        self.request("outsider cannot read private chat", "GET", f"/conversations/{conversation_id}/messages", token=outsider, expected=403)
        self.request("outsider cannot send private message", "POST", f"/conversations/{conversation_id}/messages",
                     {"body": "Message interdit du test"}, outsider, 403)
        message = self.request("participant sends real message", "POST", f"/conversations/{conversation_id}/messages",
                               {"body": label_prefix + " message client"}, client, 201)
        self.assert_true("message sender cannot be spoofed", message["sender_id"] == users["client"]["id"])
        messages = self.request("other participant receives persisted message", "GET",
                                f"/conversations/{conversation_id}/messages", token=worker)
        self.assert_true("message persisted in chat", any(m["id"] == message["id"] for m in messages))
        self.request("review before completion rejected", "POST", f"/tasks/{task_id}/reviews", {"rating": 5}, client, 409)
        started = self.request("selected worker starts task", "POST", f"/tasks/{task_id}/start", {}, worker)
        self.assert_true("task becomes in progress", started["status"] == "in_progress")
        self.request("worker cannot complete client's task", "POST", f"/tasks/{task_id}/complete", {}, worker, 403)
        completed = self.request("client completes task", "POST", f"/tasks/{task_id}/complete", {}, client)
        self.assert_true("task becomes completed", completed["status"] == "completed")
        self.request("client reviews worker", "POST", f"/tasks/{task_id}/reviews", {"rating": 5, "comment": "Évaluation fictive HTTP."}, client, 201)
        self.request("worker reviews client", "POST", f"/tasks/{task_id}/reviews", {"rating": 4}, worker, 201)
        self.request("duplicate review rejected", "POST", f"/tasks/{task_id}/reviews", {"rating": 1}, client, 409)
        self.request("outsider cannot review task", "POST", f"/tasks/{task_id}/reviews", {"rating": 5}, outsider, 403)

        favorite = self.request("add task favorite", "POST", "/favorites", {"type": "task", "id": task_id}, client)
        self.assert_true("favorite enabled", favorite["is_favorite"] is True)
        favorites = self.request("favorites feed filtered", "GET", "/tasks?favorites=1", token=client)
        self.assert_true("favorited task visible", any(t["id"] == task_id for t in favorites))
        favorite = self.request("remove task favorite", "POST", "/favorites", {"type": "task", "id": task_id}, client)
        self.assert_true("favorite disabled", favorite["is_favorite"] is False)

        service = self.request("worker publishes marketplace service", "POST", "/services", {
            "title": label_prefix + " service", "description": "Service fictif de montage pour le test HTTP.",
            "category": "Bricolage", "price": 55, "location": "Paris"}, worker, 201)
        interest = self.request("client expresses marketplace interest", "POST", f"/services/{service['id']}/interests",
                                {"message": "Je souhaite ce service fictif."}, client, 201)
        conversations = self.request("pending interest does not create chat", "GET", "/conversations", token=client)
        self.assert_true("service chat absent before acceptance", not any(c.get("service_id") == service["id"] for c in conversations))
        self.request("client cannot accept own request", "POST", f"/interests/{interest['id']}/respond", {"accept": True}, client, 403)
        accepted = self.request("service owner accepts interest", "POST", f"/interests/{interest['id']}/respond", {"accept": True}, worker)
        service_conversation = accepted["conversation_id"]
        self.assert_true("accepted interest creates conversation", isinstance(service_conversation, int))
        self.request("marketplace matched client can chat", "POST", f"/conversations/{service_conversation}/messages",
                     {"body": "Message après acceptation du service fictif."}, client, 201)

        notifications = self.request("notifications persisted", "GET", "/notifications?unread=1", token=worker)
        self.assert_true("worker has event notifications", len(notifications) > 0)
        notification_id = notifications[0]["id"]
        self.request("other user cannot read-mark notification", "POST", f"/notifications/{notification_id}/read", {}, client, 403)
        self.request("owner marks own notification read", "POST", f"/notifications/{notification_id}/read", {}, worker)

        blocked = self.request("client blocks worker", "POST", "/blocks", {"user_id": users["worker"]["id"]}, client)
        self.assert_true("block enabled", blocked["blocked"] is True)
        self.request("blocked worker cannot message client", "POST", f"/conversations/{conversation_id}/messages",
                     {"body": "Message bloqué fictif."}, worker, 403)
        self.request("block also prevents reverse message", "POST", f"/conversations/{conversation_id}/messages",
                     {"body": "Message bloqué dans l'autre sens."}, client, 403)
        self.request("client unblocks worker", "POST", "/blocks", {"user_id": users["worker"]["id"]}, client)
        self.request("logout revokes real bearer token", "POST", "/auth/logout", {}, client)
        self.request("revoked bearer no longer authenticates", "GET", "/me", token=client, expected=401)
        login = self.request("registered account can login again", "POST", "/auth/login", {
            "email": users["client"]["email"], "password": password})
        self.assert_true("new login returns authenticated fixture user", login["user"]["id"] == users["client"]["id"])
        self.request("cleanup current login token", "POST", "/auth/logout", {}, login["token"])
        self.request("cleanup worker token", "POST", "/auth/logout", {}, worker)
        self.request("cleanup outsider token", "POST", "/auth/logout", {}, outsider)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", default="http://127.0.0.1:8000/api")
    args = parser.parse_args()
    check = LiveCheck(args.base_url)
    error = None
    try:
        check.run()
    except VerificationError as problem:
        error = str(problem)
    except (KeyError, TypeError, ValueError):
        error = "Unexpected response schema; inspect the failing check in the report."
    report = {"success": error is None, "http_requests": check.http_requests,
              "assertions": len(check.checks), "passed": sum(x["passed"] for x in check.checks),
              "checks": check.checks,
              "fixture_scope": "Three newly created fictional accounts and their own records. No seeded account/profile is directly edited; normal task events may notify existing workers."}
    if error:
        report["error"] = error
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if error is None else 1


if __name__ == "__main__":
    sys.exit(main())
