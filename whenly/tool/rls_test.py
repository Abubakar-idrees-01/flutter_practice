import json, sys, urllib.request, urllib.error

env = json.load(open(sys.argv[1]))
URL, KEY = env["SUPABASE_URL"], env["SUPABASE_PUBLISHABLE_KEY"]
PW = "Test-pass-9471"

def call(method, path, body=None, token=None, prefer=None):
    h = {"apikey": KEY, "Content-Type": "application/json"}
    if token: h["Authorization"] = "Bearer " + token
    if prefer: h["Prefer"] = prefer
    req = urllib.request.Request(URL + path, method=method, headers=h,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            t = r.read().decode()
            return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t

def user(n):
    email = f"whenly.test{n}@example.com"
    s, b = call("POST", "/auth/v1/signup", {"email": email, "password": PW, "data": {"full_name": f"Test User {n}"}})
    if s != 200 or "access_token" not in (b or {}):
        s, b = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": PW})
    if "access_token" not in (b or {}):
        print("AUTH FAILED", n, s, b); sys.exit(1)
    return b["access_token"], b["user"]["id"]

def rpc(name, args, tok): return call("POST", "/rest/v1/rpc/" + name, args, tok)

results = []
def check(name, ok, detail=""):
    results.append(ok); print(("PASS  " if ok else "FAIL  ") + name + ("" if ok else f"   -> {detail}"))

A, aid = user(1); B, bid = user(2); C, cid = user(3)

s, b = call("GET", f"/rest/v1/profiles?id=eq.{aid}&select=full_name", token=A)
check("profile auto-created with name", s == 200 and b and b[0]["full_name"] == "Test User 1", (s, b))

s, priv = rpc("create_group", {"p_name": "RLS Private", "p_visibility": "private", "p_password": "secret123"}, A)
check("create private group", s == 200, (s, priv))
s, hid = rpc("create_group", {"p_name": "RLS Hidden", "p_visibility": "hidden"}, A)
check("create hidden group", s == 200, (s, hid))
s, x = rpc("create_group", {"p_name": "RLS NoPw", "p_visibility": "private"}, A)
check("private group without password rejected", s >= 400, (s, x))

s, b = call("GET", "/rest/v1/groups?select=id,name&name=like.RLS*", token=B)
ids = [g["id"] for g in (b or [])]
check("outsider can discover private group", priv in ids, b)
check("outsider cannot see hidden group", hid not in ids, b)
s, b = call("GET", f"/rest/v1/group_members?group_id=eq.{priv}&select=user_id", token=B)
check("outsider cannot see members", s == 200 and b == [], (s, b))
s, b = call("GET", "/rest/v1/group_secrets?select=*", token=A)
check("even owner cannot read secrets table", s >= 400, (s, b))

s, b = rpc("join_group", {"p_group_id": hid}, B)
check("hidden group not joinable by id", b == "not_found", (s, b))
s, b = rpc("join_group", {"p_group_id": priv, "p_password": "nope"}, B)
check("wrong password rejected", b == "wrong_password", (s, b))
s, b = rpc("join_group", {"p_group_id": priv, "p_password": "secret123"}, B)
check("correct password joins", b == "joined", (s, b))
for i in range(5): rpc("join_group", {"p_group_id": priv, "p_password": "bad%d" % i}, C)
s, b = rpc("join_group", {"p_group_id": priv, "p_password": "secret123"}, C)
check("locked out after 5 wrong tries", b == "too_many_attempts", (s, b))

s, b = rpc("get_invite_code", {"p_group_id": hid}, B)
check("non-member cannot get invite code", s >= 400, (s, b))
s, code = rpc("get_invite_code", {"p_group_id": hid}, A)
check("owner gets invite code", s == 200 and isinstance(code, str), (s, code))
s, b = rpc("join_group_by_invite", {"p_code": code}, B)
check("invite code joins hidden group", s == 200 and b == hid, (s, b))
s, b = call("GET", f"/rest/v1/groups?id=eq.{hid}&select=id", token=B)
check("member now sees hidden group", s == 200 and len(b) == 1, (s, b))

s, t = call("POST", "/rest/v1/tasks", {"group_id": priv, "title": "RLS task", "created_by": aid}, A, "return=representation")
check("owner creates task", s == 201, (s, t)); tid = t[0]["id"] if s == 201 else None
s, b = call("POST", "/rest/v1/tasks", {"group_id": priv, "title": "member task", "created_by": bid}, B)
check("plain member cannot create task", s >= 400, (s, b))
s, b = call("POST", "/rest/v1/tasks", {"group_id": priv, "title": "bad assignee", "created_by": aid, "assigned_to": cid}, A)
check("cannot assign to non-member", s >= 400, (s, b))
s, b = call("GET", f"/rest/v1/tasks?id=eq.{tid}&select=id", token=C)
check("outsider cannot read task", s == 200 and b == [], (s, b))
s, b = call("POST", "/rest/v1/task_states", {"task_id": tid, "user_id": bid, "completed_at": "now()"}, B)
check("member marks task done", s == 201, (s, b))
s, b = call("POST", "/rest/v1/task_states", {"task_id": tid, "user_id": aid, "completed_at": "now()"}, B)
check("member cannot mark done for someone else", s >= 400, (s, b))

s, b = rpc("set_member_role", {"p_group_id": priv, "p_user_id": bid, "p_role": "admin"}, B)
check("member cannot promote self", s >= 400, (s, b))
s, b = call("POST", "/rest/v1/group_members", {"group_id": priv, "user_id": cid, "role": "owner"}, C)
check("cannot insert membership directly", s >= 400, (s, b))
s, b = call("PATCH", f"/rest/v1/profiles?id=eq.{bid}", {"app_role": "super_admin"}, B)
check("cannot make self super admin", s >= 400, (s, b))
s, b = call("PATCH", f"/rest/v1/profiles?id=eq.{bid}", {"plan": "pro"}, B)
check("cannot give self Pro plan", s >= 400, (s, b))
s, b = rpc("set_member_role", {"p_group_id": priv, "p_user_id": bid, "p_role": "viewer"}, A)
check("owner sets viewer role", s in (200, 204), (s, b))
s, b = call("PATCH", f"/rest/v1/task_states?task_id=eq.{tid}&user_id=eq.{bid}", {"completed_at": None}, B, "return=representation")
check("viewer cannot change task progress", s >= 400 or b == [], (s, b))
s, b = rpc("remove_member", {"p_group_id": priv, "p_user_id": aid}, B)
check("viewer cannot remove owner", s >= 400, (s, b))
s, b = call("DELETE", f"/rest/v1/groups?id=eq.{priv}", token=B, prefer="return=representation")
check("non-owner cannot delete group", b == [] or s >= 400, (s, b))

for g in (priv, hid):
    s, b = call("DELETE", f"/rest/v1/groups?id=eq.{g}", token=A, prefer="return=representation")
    check("owner deletes group (cleanup)", s == 200 and len(b) == 1, (s, b))

print(f"\n{sum(results)}/{len(results)} passed")
