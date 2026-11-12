"""Live checks for the tasks API and the every-minute cron job."""
import datetime, json, sys, time, urllib.request, urllib.error

env = json.load(open(sys.argv[1]))
URL, KEY = env["SUPABASE_URL"], env["SUPABASE_PUBLISHABLE_KEY"]

def call(method, path, body=None, token=None, prefer=None):
    h = {"apikey": KEY, "Content-Type": "application/json"}
    if token: h["Authorization"] = "Bearer " + token
    if prefer: h["Prefer"] = prefer
    req = urllib.request.Request(URL + path, method=method, headers=h,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t

def login(n):
    s, b = call("POST", "/auth/v1/token?grant_type=password",
                {"email": f"whenly.test{n}@example.com", "password": "Test-pass-9471"})
    return b["access_token"], b["user"]["id"]

def rpc(name, args, tok): return call("POST", "/rest/v1/rpc/" + name, args, tok)
def iso(delta): return (datetime.datetime.now(datetime.timezone.utc) + delta).isoformat()

ok_all = []
def check(name, ok, detail=""):
    ok_all.append(ok); print(("PASS  " if ok else "FAIL  ") + name + ("" if ok else f"   -> {detail}"))

A, aid = login(1); B, bid = login(2); C, cid = login(3)
s, gid = rpc("create_group", {"p_name": "Tasks test", "p_visibility": "public"}, A)
rpc("join_group", {"p_group_id": gid}, B)

s, t = call("POST", "/rest/v1/tasks", {"group_id": gid, "title": "For everyone", "created_by": aid,
            "due_at": iso(datetime.timedelta(hours=2)), "remind_at": iso(datetime.timedelta(hours=1))}, A, "return=representation")
check("create group-wide task", s == 201, (s, t)); t1 = t[0]["id"]
s, t = call("POST", "/rest/v1/tasks", {"group_id": gid, "title": "Only B", "created_by": aid, "assigned_to": bid}, A, "return=representation")
check("create task assigned to B", s == 201, (s, t)); t2 = t[0]["id"]
s, t = call("POST", "/rest/v1/tasks", {"group_id": gid, "title": "bad", "created_by": aid,
            "due_at": iso(datetime.timedelta(hours=1)), "remind_at": iso(datetime.timedelta(hours=2))}, A)
check("reminder after deadline rejected", s >= 400, (s, t))
s, t = call("POST", "/rest/v1/tasks", {"group_id": gid, "title": "bad", "created_by": aid, "recurrence": "daily"}, A)
check("repeat without deadline rejected", s >= 400, (s, t))
s, t = call("PATCH", f"/rest/v1/tasks?id=eq.{t1}", {"reminded_at": iso(datetime.timedelta())}, A)
check("client cannot write bookkeeping columns", s >= 400, (s, t))

s, rows = rpc("list_tasks", {"p_group_id": gid}, B)
check("member lists group tasks", s == 200 and len(rows) == 2, (s, rows))
row = next(r for r in rows if r["id"] == t1)
check("member can act but not edit", row["can_act"] and not row["can_edit"] and not row["can_manage"], row)
check("progress hidden from member by default", row["done_count"] is None and row["target_count"] is None and not row["can_see_progress"], row)
s, rows = rpc("list_tasks", {"p_task_id": t1}, A)
check("owner sees counts", rows[0]["target_count"] == 2 and rows[0]["done_count"] == 0 and rows[0]["can_see_progress"] and rows[0]["can_manage"], rows)
s, rows = rpc("list_tasks", {}, A)
check("A's to-do list skips B's task", s == 200 and [r["id"] for r in rows if r["group_id"] == gid] == [t1], rows)
s, rows = rpc("list_tasks", {"p_group_id": gid}, C)
check("outsider lists nothing", s == 200 and rows == [], (s, rows))

s, b = rpc("set_task_done", {"p_task_id": t2, "p_done": True}, A)
check("cannot complete someone else's task", s >= 400, (s, b))
s, b = rpc("snooze_task", {"p_task_id": t1, "p_until": iso(datetime.timedelta(minutes=30))}, B)
check("snooze", s in (200, 204), (s, b))
s, rows = rpc("list_tasks", {"p_task_id": t1}, B)
check("snooze is saved", rows and rows[0]["my_snoozed_until"] is not None, rows)
s, b = rpc("set_task_done", {"p_task_id": t1, "p_done": True}, B)
check("mark done", s in (200, 204), (s, b))
s, rows = rpc("list_tasks", {"p_task_id": t1}, A)
check("done count visible to others", rows and rows[0]["done_count"] == 1, rows)
s, b = rpc("snooze_task", {"p_task_id": t1, "p_until": iso(datetime.timedelta(minutes=30))}, B)
check("cannot snooze a done task", s >= 400, (s, b))
s, rows = rpc("task_progress", {"p_task_id": t1}, A)
check("progress lists both members", s == 200 and len(rows) == 2 and rows[0]["user_id"] == bid, rows)
s, rows = rpc("task_progress", {"p_task_id": t1}, C)
check("outsider sees no progress", s == 200 and rows == [], (s, rows))

# Privacy: A (owner) also finishes; B must not learn that until A turns sharing on.
rpc("set_task_done", {"p_task_id": t1, "p_done": True}, A)
s, rows = rpc("task_progress", {"p_task_id": t1}, B)
check("member cannot list who finished", s == 200 and rows == [], (s, rows))
s, rows = call("GET", f"/rest/v1/task_states?task_id=eq.{t1}&select=user_id", token=B)
check("member reads only own progress row", s == 200 and [r["user_id"] for r in rows] == [bid], (s, rows))
s, b = call("PATCH", f"/rest/v1/tasks?id=eq.{t1}", {"show_progress": True}, B, "return=representation")
check("member cannot turn sharing on", s >= 400 or b == [], (s, b))
s, b = call("PATCH", f"/rest/v1/tasks?id=eq.{t1}", {"show_progress": True}, A, "return=representation")
check("owner turns sharing on", s == 200 and b and b[0]["show_progress"] is True, (s, b))
s, rows = rpc("list_tasks", {"p_task_id": t1}, B)
check("member now sees counts", rows and rows[0]["done_count"] == 2 and rows[0]["target_count"] == 2 and rows[0]["can_see_progress"], rows)
s, rows = rpc("task_progress", {"p_task_id": t1}, B)
check("member now sees who finished", s == 200 and len(rows) == 2, (s, rows))
s, rows = call("GET", f"/rest/v1/task_states?task_id=eq.{t1}&select=user_id", token=B)
check("member now reads all progress rows", s == 200 and len(rows) == 2, (s, rows))
rpc("set_task_done", {"p_task_id": t1, "p_done": False}, A)
s, b = rpc("set_task_done", {"p_task_id": t1, "p_done": False}, B)
check("undo done", s in (200, 204), (s, b))

for fn, args in (("claim_notifications", {}), ("process_due_notifications", {}), ("kick_push", {}),
                 ("queue_task_notification", {"p_task_id": t1, "p_kind": "reminder"})):
    s, b = rpc(fn, args, A)
    check(f"user cannot call {fn}", s >= 400, (s, b))
for table in ("notification_outbox", "internal_settings"):
    s, b = call("GET", f"/rest/v1/{table}?select=*", token=A)
    check(f"user cannot read {table}", s >= 400, (s, b))

# Cron: a daily task whose deadline already passed must roll forward by itself.
s, t = call("POST", "/rest/v1/tasks", {"group_id": gid, "title": "Daily", "created_by": aid, "recurrence": "daily",
            "due_at": iso(datetime.timedelta(hours=-1))}, A, "return=representation")
check("create repeating task", s == 201, (s, t)); t3 = t[0]["id"]
rpc("set_task_done", {"p_task_id": t3, "p_done": True}, A)
rolled = False
for _ in range(16):
    time.sleep(6)
    s, rows = rpc("list_tasks", {"p_task_id": t3}, A)
    due = datetime.datetime.fromisoformat(rows[0]["due_at"])
    if due > datetime.datetime.now(datetime.timezone.utc):
        rolled = rows[0]["my_completed_at"] is None; break
check("cron rolls a repeating task forward and resets progress", rolled, rows)

s, b = call("DELETE", f"/rest/v1/groups?id=eq.{gid}", token=A, prefer="return=representation")
check("cleanup", s == 200 and len(b) == 1, (s, b))
print(f"\n{sum(ok_all)}/{len(ok_all)} passed")
