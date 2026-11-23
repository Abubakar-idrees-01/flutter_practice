"""Live checks for the staff tools: report cases, importance, warnings
(manual and automatic), timed bans, users, groups, announcements, history.

Uses throwaway accounts and deletes everything it made at the end, so it is
safe to run against the real project. Needs psycopg and the server .env:

    python tool/admin_tools_test.py env/dev.json .env
"""
import json, sys, time, urllib.request, urllib.error
import psycopg

env = json.load(open(sys.argv[1]))
URL, KEY = env["SUPABASE_URL"], env["SUPABASE_PUBLISHABLE_KEY"]
srv = dict(l.strip().split("=", 1) for l in open(sys.argv[2]) if "=" in l and not l.startswith("#"))
DSN = f"postgresql://postgres.{srv['SUPABASE_PROJECT_REF']}:{srv['SUPABASE_DB_PASSWORD']}@{srv['SUPABASE_DB_HOST']}:5432/postgres"
PW = "Test-pass-9471"
RUN = str(int(time.time()))


def call(method, path, body=None, token=None):
    # The free plan (and home internet) sometimes hiccups: try a few times.
    for attempt in range(6):
        try:
            return _call(method, path, body, token)
        except (TimeoutError, urllib.error.URLError) as e:
            if isinstance(e, urllib.error.HTTPError) or attempt == 5:
                raise
            time.sleep(5)


def _call(method, path, body=None, token=None):
    h = {"apikey": KEY, "Content-Type": "application/json"}
    if token: h["Authorization"] = "Bearer " + token
    req = urllib.request.Request(URL + path, method=method, headers=h,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t


def rpc(name, args, tok): return call("POST", "/rest/v1/rpc/" + name, args, tok)


def db():
    return psycopg.connect(DSN, autocommit=True, keepalives=1, keepalives_idle=5)


made = []  # user ids to delete at the end


def account(tag, name):
    """A new confirmed account, made directly in the database."""
    email = f"whenly.admintest.{tag}.{RUN}@example.com"
    with db() as c:
        uid = c.execute(
            """insert into auth.users (instance_id, id, aud, role, email, encrypted_password,
                 email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                 confirmation_token, recovery_token, email_change_token_new, email_change)
               values ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated',
                 'authenticated', %s, extensions.crypt(%s, extensions.gen_salt('bf')), now(),
                 '{"provider":"email","providers":["email"]}', %s, now(), now(), '', '', '', '')
               returning id""",
            (email, PW, json.dumps({"full_name": name}))).fetchone()[0]
        c.execute("""insert into auth.identities (provider_id, user_id, identity_data, provider,
                       last_sign_in_at, created_at, updated_at)
                     values (%s, %s, %s, 'email', now(), now(), now())""",
                  (str(uid), uid, json.dumps({"sub": str(uid), "email": email})))
    made.append(str(uid))
    return email, str(uid)


def sign_in(email):
    s, b = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": PW})
    return b["access_token"] if s == 200 else None


ok_all = []
def check(name, ok, detail=""):
    ok_all.append(ok); print(("PASS  " if ok else "FAIL  ") + name + ("" if ok else f"   -> {detail}"))


try:
    mails = {}
    for tag, name in [("owner", "Owner Test"), ("r1", "Reporter One"), ("r2", "Reporter Two"),
                      ("r3", "Reporter Three"), ("bad", "Rude Member"), ("mod", "Mod Test"),
                      ("boss", "Boss Test")]:
        mails[tag] = account(tag, name)
    tok = {t: sign_in(m[0]) for t, m in mails.items()}
    uid = {t: m[1] for t, m in mails.items()}
    check("test accounts can sign in", all(tok.values()), tok)

    with db() as c:
        c.execute("update public.profiles set app_role = 'moderator' where id = %s", (uid["mod"],))
        c.execute("update public.profiles set app_role = 'super_admin' where id = %s", (uid["boss"],))
    MOD, BOSS = tok["mod"], tok["boss"]

    s, g = rpc("create_group", {"p_name": f"Admin test {RUN}", "p_visibility": "public"}, tok["owner"])
    for t in ("r1", "r2", "r3", "bad"):
        rpc("join_group", {"p_group_id": g}, tok[t])

    # ---- reports become cases
    s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Spam or advertising: links", "p_category": "spam"}, tok["r1"])
    check("report with a type", s in (200, 204), (s, b))
    s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Spam or advertising"}, tok["r2"])
    check("older app without a type still works", s in (200, 204), (s, b))
    s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Harassment or hate: insults", "p_user_id": uid["bad"]}, tok["r1"])

    s, b = rpc("list_report_cases", {}, tok["r1"])
    check("normal users cannot list cases", s >= 400, (s, b))
    s, cases = rpc("list_report_cases", {}, MOD)
    mine = [c for c in (cases or []) if c["group_id"] == g] if s == 200 else []
    group_case = next((c for c in mine if c["reported_user_id"] is None), None)
    member_case = next((c for c in mine if c["reported_user_id"] == uid["bad"]), None)
    check("two reports on a group are one case", group_case is not None and group_case["report_count"] == 2, mine)
    check("type read from the reason", group_case and group_case["categories"] == ["spam"], group_case)
    check("spam case is low importance", group_case and group_case["priority"] == "low", group_case)
    check("harassment case is high importance", member_case and member_case["priority"] == "high", member_case)
    check("high cases come first", mine and mine[0]["priority"] == "high", [c["priority"] for c in mine])
    check("case shows the owner", group_case and group_case["owner_name"] == "Owner Test", group_case)
    check("no automatic warning after 2 reporters", group_case and group_case["warned_at"] is None, group_case)

    # ---- automatic warning at 3 different reporters
    s, b = rpc("submit_report", {"p_group_id": g, "p_reason": "Spam or advertising"}, tok["r3"])
    s, cases = rpc("list_report_cases", {}, MOD)
    group_case = next(c for c in cases if c["group_id"] == g and c["reported_user_id"] is None)
    check("3 reporters trigger an automatic warning", group_case["warned_at"] is not None, group_case)
    s, notes = rpc("my_notices", {}, tok["owner"])
    warn = [n for n in (notes or []) if n["kind"] == "warning"]
    check("owner got exactly one warning", len(warn) == 1, notes)
    check("warning names the reason", warn and "Spam or advertising" in warn[0]["body"], warn)
    check("warning is unread", warn and warn[0]["unread"], warn)
    check("warning does not name who reported", warn and "Reporter" not in warn[0]["body"], warn)
    s, b = rpc("mark_notices_seen", {}, tok["owner"])
    s, notes = rpc("my_notices", {}, tok["owner"])
    check("notices can be marked read", s == 200 and not any(n["unread"] for n in notes), notes)
    s, notes = rpc("my_notices", {}, tok["r1"])
    check("others do not see the warning", s == 200 and not any(n["kind"] == "warning" for n in notes), notes)

    # ---- manual warning and ban from a member case
    s, b = rpc("act_on_report", {"p_report_id": member_case["report_id"], "p_action": "warn", "p_ban_days": 7, "p_note": "Stop insulting people"}, tok["r1"])
    check("normal users cannot act on reports", s >= 400, (s, b))
    s, b = rpc("act_on_report", {"p_report_id": member_case["report_id"], "p_action": "warn", "p_ban_days": 7, "p_note": "Stop insulting people"}, MOD)
    check("staff warns a reported member", s in (200, 204), (s, b))
    s, notes = rpc("my_notices", {}, tok["bad"])
    w = next((n for n in notes if n["kind"] == "warning"), None)
    check("warning says the ban period and note", w and "7 days" in w["body"] and "Stop insulting" in w["body"], notes)
    s, b = rpc("act_on_report", {"p_report_id": member_case["report_id"], "p_action": "ban", "p_ban_days": 0}, MOD)
    check("a 0 day ban is refused", s >= 400, (s, b))
    s, b = rpc("act_on_report", {"p_report_id": member_case["report_id"], "p_action": "ban", "p_ban_days": 3}, MOD)
    check("staff bans for 3 days", s in (200, 204), (s, b))
    check("banned member cannot sign in", sign_in(mails["bad"][0]) is None)
    with db() as c:
        until = c.execute("select banned_until from auth.users where id = %s", (uid["bad"],)).fetchone()[0]
    check("ban ends in about 3 days", until is not None and 2.9 < (until.timestamp() - time.time()) / 86400 < 3.1, until)
    s, closed = rpc("list_report_cases", {"p_open": False}, MOD)
    c1 = next((c for c in closed if c["reported_user_id"] == uid["bad"]), None)
    check("closed case says what was done", c1 and c1["resolution"] == "Account banned for 3 days", c1)

    s, bans = rpc("admin_list_bans", {}, MOD)
    check("banned list shows the member and reason", s == 200 and any(x["user_id"] == uid["bad"] and "Harassment" in x["reason"] for x in bans), bans)
    s, b = rpc("admin_unban_user", {"p_user_id": uid["bad"]}, MOD)
    check("staff unbans", s in (200, 204), (s, b))
    check("unbanned member can sign in again", sign_in(mails["bad"][0]) is not None)

    # ---- users
    s, users = rpc("admin_search_users", {"p_query": f"admintest.bad.{RUN}"}, MOD)
    check("search users by email", s == 200 and len(users) == 1 and users[0]["full_name"] == "Rude Member", users)
    check("user row counts reports and groups", users and users[0]["report_count"] == 1 and users[0]["group_count"] == 1, users)
    s, b = rpc("admin_search_users", {}, tok["r1"])
    check("normal users cannot search users", s >= 400, (s, b))
    s, gs = rpc("admin_user_groups", {"p_user_id": uid["owner"]}, MOD)
    check("staff sees a user's groups", s == 200 and gs and gs[0]["role"] == "owner", gs)
    s, b = rpc("admin_ban_user", {"p_user_id": uid["boss"], "p_days": 1, "p_reason": "test"}, MOD)
    check("staff cannot be banned", s >= 400, (s, b))
    s, b = rpc("admin_ban_user", {"p_user_id": uid["r3"], "p_days": None, "p_reason": "x"}, MOD)
    check("a ban needs a reason", s >= 400, (s, b))
    s, b = rpc("admin_warn_user", {"p_user_id": uid["r3"], "p_message": "Please keep group names polite", "p_ban_days": 1}, MOD)
    check("staff sends a direct warning", s in (200, 204), (s, b))
    s, b = rpc("admin_set_role", {"p_user_id": uid["r3"], "p_role": "moderator"}, MOD)
    check("moderators cannot change roles", s >= 400, (s, b))
    s, b = rpc("admin_set_role", {"p_user_id": uid["r3"], "p_role": "super_admin"}, BOSS)
    check("nobody becomes super admin from the app", s >= 400, (s, b))
    s, b = rpc("admin_set_role", {"p_user_id": uid["r3"], "p_role": "moderator"}, BOSS)
    check("super admin makes a moderator", s in (200, 204), (s, b))
    s, b = rpc("admin_stats", {}, tok["r3"])
    check("the new moderator has staff access", s == 200, (s, b))
    s, b = rpc("admin_set_role", {"p_user_id": uid["r3"], "p_role": "user"}, BOSS)
    s, b = rpc("admin_stats", {}, tok["r3"])
    check("and loses it again", s >= 400, (s, b))

    # ---- groups
    s, hid = rpc("create_group", {"p_name": f"Admin hidden {RUN}", "p_visibility": "hidden"}, tok["owner"])
    s, gl = rpc("admin_search_groups", {"p_query": f"Admin hidden {RUN}"}, MOD)
    check("staff finds hidden groups", s == 200 and len(gl) == 1 and gl[0]["owner_name"] == "Owner Test", gl)
    s, gl = rpc("admin_search_groups", {"p_query": f"Admin test {RUN}"}, MOD)
    check("group row counts open reports", gl and gl[0]["open_report_count"] == 3, gl)
    s, mem = rpc("admin_group_members", {"p_group_id": g}, MOD)
    check("staff sees group members", s == 200 and len(mem) == 5 and mem[0]["role"] == "owner", mem)
    s, b = rpc("admin_delete_group", {"p_group_id": hid, "p_reason": "Test"}, tok["r1"])
    check("normal users cannot use admin delete", s >= 400, (s, b))
    s, b = rpc("admin_delete_group", {"p_group_id": hid, "p_reason": "Breaks the rules"}, MOD)
    check("staff deletes a group directly", s in (200, 204), (s, b))
    s, notes = rpc("my_notices", {}, tok["owner"])
    check("owner is told why the group was removed", any("Breaks the rules" in n["body"] for n in notes), notes)

    # ---- deleting a group from its report case
    s, b = rpc("act_on_report", {"p_report_id": group_case["report_id"], "p_action": "delete_group"}, MOD)
    check("staff deletes the reported group", s in (200, 204), (s, b))
    s, cases = rpc("list_report_cases", {}, MOD)
    check("no open cases left for it", not any(c["group_name"] == f"Admin test {RUN}" for c in cases), cases)

    # ---- announcements and history (refusals only: a real one would reach real phones)
    s, b = rpc("admin_send_announcement", {"p_title": "Hello", "p_body": "Test"}, MOD)
    check("moderators cannot send announcements", s >= 400, (s, b))
    s, b = rpc("admin_send_announcement", {"p_title": "", "p_body": "Test"}, BOSS)
    check("an announcement needs a title", s >= 400, (s, b))
    s, b = rpc("admin_list_log", {}, MOD)
    check("moderators cannot read the history", s >= 400, (s, b))
    s, log = rpc("admin_list_log", {}, BOSS)
    actions = [l["action"] for l in (log or []) if RUN in l["summary"] or "Rude Member" in l["summary"] or "Owner Test" in l["summary"] or "Reporter Three" in l["summary"]]
    check("history records the actions", s == 200 and {"warn", "ban", "unban", "role", "delete_group"} <= set(actions), actions)
    auto = [l for l in log if l["summary"].startswith("Automatic warning")]
    check("automatic warnings show no person", auto and auto[0]["actor_name"] is None, auto[:1])
finally:
    with db() as c:
        c.execute("delete from public.reports where group_name like %s", (f"Admin % {RUN}",))
        c.execute("delete from public.groups where owner_id = any(%s::uuid[])", (made,))
        c.execute("delete from public.admin_log where summary like %s or summary like any(%s)",
                  (f"%{RUN}%", ["%Rude Member%", "%Owner Test%", "%Reporter Three%"]))
        c.execute("delete from auth.users where id = any(%s::uuid[])", (made,))
        left = c.execute("select count(*) from auth.users where email like %s", (f"%{RUN}@example.com",)).fetchone()[0]
    print(f"cleanup: {len(made)} test accounts deleted, {left} left")

print(f"\n{sum(ok_all)}/{len(ok_all)} passed")
sys.exit(0 if all(ok_all) else 1)
