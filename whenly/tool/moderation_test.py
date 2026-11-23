"""Live checks for blocking, reporting, staff tools and account deletion.

Needs psycopg and the server .env (it promotes a test account to moderator
for the staff checks, then demotes it again):

    python tool/moderation_test.py env/dev.json .env
"""
import json, sys, time, urllib.request, urllib.error
import psycopg

env = json.load(open(sys.argv[1]))
URL, KEY = env["SUPABASE_URL"], env["SUPABASE_PUBLISHABLE_KEY"]
srv = dict(l.strip().split("=", 1) for l in open(sys.argv[2]) if "=" in l and not l.startswith("#"))
DSN = f"postgresql://postgres.{srv['SUPABASE_PROJECT_REF']}:{srv['SUPABASE_DB_PASSWORD']}@{srv['SUPABASE_DB_HOST']}:5432/postgres"
PW = "Test-pass-9471"
RUN = str(int(time.time()))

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

def account(email, name):
    s, b = call("POST", "/auth/v1/signup", {"email": email, "password": PW, "data": {"full_name": name}})
    if s != 200 or "access_token" not in (b or {}):
        s, b = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": PW})
    assert "access_token" in (b or {}), (email, s, b)
    return b["access_token"], b["user"]["id"]

def can_sign_in(email):
    s, b = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": PW})
    return s == 200

def rpc(name, args, tok): return call("POST", "/rest/v1/rpc/" + name, args, tok)

ok_all = []
def check(name, ok, detail=""):
    ok_all.append(ok); print(("PASS  " if ok else "FAIL  ") + name + ("" if ok else f"   -> {detail}"))

A, aid = account("whenly.test1@example.com", "Test User 1")
B, bid = account("whenly.test2@example.com", "Test User 2")
C, cid = account("whenly.test3@example.com", "Test User 3")
# Throwaway accounts, unique per run because this test deletes and bans them.
leaver_mail, banned_mail = f"whenly.leaver{RUN}@example.com", f"whenly.banned{RUN}@example.com"
L, lid = account(leaver_mail, "Leaver")
X, xid = account(banned_mail, "Rule Breaker")

# ---- blocking
s, g = rpc("create_group", {"p_name": f"Mod test {RUN}", "p_visibility": "public"}, A)
rpc("join_group", {"p_group_id": g}, B)
s, b = rpc("remove_member", {"p_group_id": g, "p_user_id": bid, "p_block": True}, A)
check("owner removes and blocks a member", s in (200, 204), (s, b))
s, b = rpc("join_group", {"p_group_id": g}, B)
check("blocked person cannot rejoin", b == "not_found", (s, b))
s, code = rpc("get_invite_code", {"p_group_id": g}, A)
s, b = rpc("join_group_by_invite", {"p_code": code}, B)
check("blocked person cannot use the invite code", s >= 400, (s, b))
s, rows = rpc("search_groups", {"p_query": f"Mod test {RUN}"}, B)
check("blocked person no longer finds the group", s == 200 and rows == [], (s, rows))
s, rows = rpc("list_blocked_members", {"p_group_id": g}, A)
check("owner sees the blocked list", s == 200 and [r["user_id"] for r in rows] == [bid], (s, rows))
s, b = rpc("list_blocked_members", {"p_group_id": g}, C)
check("outsider cannot see the blocked list", s >= 400, (s, b))
s, b = rpc("unblock_member", {"p_group_id": g, "p_user_id": bid}, A)
s, b = rpc("join_group", {"p_group_id": g}, B)
check("unblocked person can join again", b == "joined", (s, b))

# ---- reporting
rpc("join_group", {"p_group_id": g}, X)
s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Spam group"}, C)
check("anyone who can see a group can report it", s in (200, 204), (s, b))
s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Rude messages", "p_user_id": xid}, B)
check("a member can report another member", s in (200, 204), (s, b))
s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Rude", "p_user_id": xid}, C)
check("an outsider cannot report a member", s >= 400, (s, b))
s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "x"}, C)
check("a report needs a reason", s >= 400, (s, b))
s, hid = rpc("create_group", {"p_name": f"Mod hidden {RUN}", "p_visibility": "hidden"}, A)
s, b = rpc("submit_report", {"p_group_id": hid, "p_reason": "guessing ids"}, C)
check("a hidden group cannot be probed by reporting it", s >= 400, (s, b))
s, b = rpc("list_report_cases", {}, C)
check("normal users cannot read reports", s >= 400, (s, b))
s, b = call("GET", "/rest/v1/reports?select=*", token=C)
check("reports table is closed to the app", s >= 400, (s, b))
s, b = rpc("admin_stats", {}, C)
check("normal users cannot read admin stats", s >= 400, (s, b))

# ---- staff (C becomes a moderator for a moment)
with psycopg.connect(DSN, autocommit=True) as db:
    db.execute("update public.profiles set app_role = 'moderator' where id = %s", (cid,))
    try:
        s, reports = rpc("list_report_cases", {}, C)
        mine = [r for r in (reports or []) if r["group_id"] == g] if s == 200 else []
        check("staff lists open report cases", s == 200 and len(mine) == 2, (s, reports))
        s, stats = rpc("admin_stats", {}, C)
        check("staff reads stats", s == 200 and stats["open_reports"] >= 2, (s, stats))
        group_report = next(r for r in mine if r["reported_user_id"] is None)
        user_report = next(r for r in mine if r["reported_user_id"] == xid)
        s, b = rpc("act_on_report", {"p_report_id": group_report["report_id"], "p_action": "dismiss"}, C)
        check("staff dismisses a report", s in (200, 204), (s, b))
        s, b = rpc("act_on_report", {"p_report_id": group_report["report_id"], "p_action": "dismiss"}, C)
        check("a closed report cannot be closed again", s >= 400, (s, b))
        check("reported account can sign in before the ban", can_sign_in(banned_mail))
        s, b = rpc("act_on_report", {"p_report_id": user_report["report_id"], "p_action": "ban"}, C)
        check("staff bans the reported account", s in (200, 204), (s, b))
        check("banned account can no longer sign in", not can_sign_in(banned_mail))
        s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Still spam"}, B)
        s, reports = rpc("list_report_cases", {}, C)
        again = next(r for r in reports if r["group_id"] == g)
        s, b = rpc("act_on_report", {"p_report_id": again["report_id"], "p_action": "delete_group"}, C)
        check("staff deletes a reported group", s in (200, 204), (s, b))
        s, rows = call("GET", f"/rest/v1/groups?id=eq.{g}&select=id", token=A)
        check("the group is gone", s == 200 and rows == [], (s, rows))
        s, done = rpc("list_report_cases", {"p_open": False}, C)
        check("the report record survives the group", any(r["group_name"] == f"Mod test {RUN}" for r in done), done)
    finally:
        db.execute("update public.profiles set app_role = 'user' where id = %s", (cid,))
        db.execute("delete from public.reports where group_name like %s", (f"Mod %{RUN}",))
        db.execute("delete from auth.users where id = %s", (xid,))
s, b = rpc("list_report_cases", {}, C)
check("moderator rights are gone again", s >= 400, (s, b))

# ---- account deletion
s, shared = rpc("create_group", {"p_name": f"Leaver shared {RUN}", "p_visibility": "public"}, L)
s, solo = rpc("create_group", {"p_name": f"Leaver solo {RUN}", "p_visibility": "public"}, L)
rpc("join_group", {"p_group_id": shared}, B)
rpc("join_group", {"p_group_id": g}, L)  # g is gone; harmless
s, t = call("POST", "/rest/v1/tasks", {"group_id": shared, "title": "Leaver's own", "created_by": lid, "assigned_to": lid}, L, "return=representation")
s, t2 = call("POST", "/rest/v1/tasks", {"group_id": shared, "title": "For all", "created_by": lid}, L, "return=representation")
s, b = rpc("delete_my_account", {}, L)
check("account deletes itself", s in (200, 204), (s, b))
check("deleted account can no longer sign in", not can_sign_in(leaver_mail))
s, rows = rpc("my_groups", {}, B)
row = next((r for r in rows if r["id"] == shared), None)
check("shared group passes to the remaining member", row is not None and row["my_role"] == "owner", rows)
s, rows = call("GET", f"/rest/v1/groups?id=eq.{solo}&select=id", token=B)
check("a group with nobody left is deleted", s == 200 and rows == [], (s, rows))
s, rows = rpc("list_tasks", {"p_group_id": shared}, B)
check("their personal task is removed, shared task stays", [r["title"] for r in rows] == ["For all"], rows)

for gid in (shared, hid):
    owner = B if gid == shared else A
    call("DELETE", f"/rest/v1/groups?id=eq.{gid}", token=owner)
print(f"\n{sum(ok_all)}/{len(ok_all)} passed")
