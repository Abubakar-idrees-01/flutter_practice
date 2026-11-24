"""Live test of MateMind's online backend (Supabase project yezwrgqoiohavcvxgtaw).

Plays real games between two test accounts through the same API the app
uses: friends, challenges, the `game` move-check function, clocks, draws,
resigning, aborting, reactions and the security rules.

    MM_A_EMAIL=... MM_B_EMAIL=... MM_PASSWORD=... python3 tool/online_live_test.py

Both accounts must exist and be throwaway (they get friended, rated and
challenged). Add --timeout to also play a 1-minute game until a flag (~65 s).
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request

URL = "https://yezwrgqoiohavcvxgtaw.supabase.co"
KEY = "sb_publishable_BN8ZFVdlFdkHcOn2q2BUVA_NwjJs6ae"

failures = []


def call(method, path, body=None, token=None):
    headers = {"apikey": KEY, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(URL + path, data=data, method=method,
                                     headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            text = response.read().decode()
            return response.status, json.loads(text) if text else None
    except urllib.error.HTTPError as error:
        text = error.read().decode()
        try:
            return error.code, json.loads(text)
        except ValueError:
            return error.code, text


def check(name, condition, detail=""):
    print(("  ok   " if condition else "  FAIL ") + name +
          ("" if condition else f"  -> {detail}"))
    if not condition:
        failures.append(name)


class Player:
    def __init__(self, email, password):
        status, body = call("POST", "/auth/v1/token?grant_type=password",
                            {"email": email, "password": password})
        if status != 200:
            sys.exit(f"Could not sign in {email}: {body}")
        self.token = body["access_token"]
        self.id = body["user"]["id"]

    def rpc(self, name, **params):
        return call("POST", f"/rest/v1/rpc/{name}", params, self.token)

    def select(self, path):
        return call("GET", f"/rest/v1/{path}", token=self.token)

    def move(self, game, uci, ply):
        return call("POST", "/functions/v1/game",
                    {"game_id": game, "uci": uci, "ply": ply}, self.token)

    def game(self, game):
        _, rows = self.select(f"games?id=eq.{game}&select=*")
        return rows[0] if rows else None


def new_game(a, b, base_ms=None, increment_ms=0, color="white"):
    status, game = a.rpc("challenge", p_opponent=b.id, p_color=color,
                         p_base_ms=base_ms, p_increment_ms=increment_ms)
    assert status == 200, game
    status, body = b.rpc("answer_challenge", p_game=game, p_accept=True)
    assert status in (200, 204), body
    return game


def play(a, b, game, moves):
    """Plays alternating moves (a is White). Returns the last answer."""
    answer = None
    for ply, uci in enumerate(moves):
        player = a if ply % 2 == 0 else b
        status, answer = player.move(game, uci, ply)
        if status != 200 or answer.get("result") != "ok":
            return status, answer
    return 200, answer


def main():
    a = Player(os.environ["MM_A_EMAIL"], os.environ["MM_PASSWORD"])
    b = Player(os.environ["MM_B_EMAIL"], os.environ["MM_PASSWORD"])

    print("Players")
    _, me = a.select(f"profiles?id=eq.{a.id}&select=username,rating")
    check("profile made at sign-up", len(me) == 1, me)
    name_a = me[0]["username"]
    _, b_rows = b.select(f"profiles?id=eq.{b.id}&select=username")
    name_b = b_rows[0]["username"]
    _, available = call("POST", "/rest/v1/rpc/username_available",
                        {"p_name": name_a.upper()})
    check("username check ignores case", available is False, available)
    status, _ = call("GET", "/rest/v1/profiles?select=id")
    _, anon_rows = call("GET", "/rest/v1/profiles?select=id")
    check("logged-out visitors see no profiles",
          anon_rows == [] or status >= 400, anon_rows)
    _, bad = a.rpc("set_username", p_name="no spaces!")
    check("invalid username refused", bad == "invalid", bad)

    print("Friends")
    a.rpc("remove_friend", p_other=b.id)
    status, body = a.rpc("challenge", p_opponent=b.id, p_color="white",
                         p_base_ms=None, p_increment_ms=0)
    check("cannot challenge a stranger", status >= 400, body)
    _, sent = a.rpc("add_friend", p_username=name_b)
    check("friend request sent", sent == "sent", sent)
    _, again = a.rpc("add_friend", p_username=name_b)
    check("second request says pending", again == "pending", again)
    _, rows = b.select("friendships?select=requester,status")
    check("they see the request", any(r["requester"] == a.id for r in rows), rows)
    b.rpc("answer_friend", p_requester=a.id, p_accept=True)
    _, rows = a.select("friendships?select=status")
    check("now friends", rows and rows[0]["status"] == "accepted", rows)
    _, self_add = a.rpc("add_friend", p_username=name_a)
    check("cannot friend yourself", self_add == "self", self_add)

    print("Challenges")
    status, game = a.rpc("challenge", p_opponent=b.id, p_color="black",
                         p_base_ms=300000, p_increment_ms=2000)
    check("challenge made", status == 200, game)
    g = b.game(game)
    check("challenger plays black", g["black"] == a.id and g["white"] == b.id, g)
    status, body = a.rpc("answer_challenge", p_game=game, p_accept=True)
    check("challenger cannot accept own challenge", status >= 400, body)
    b.rpc("answer_challenge", p_game=game, p_accept=False)
    check("declined", a.game(game)["status"] == "declined")
    status, game = a.rpc("challenge", p_opponent=b.id, p_color="white",
                         p_base_ms=None, p_increment_ms=0)
    a.rpc("cancel_challenge", p_game=game)
    check("cancelled", a.game(game)["status"] == "cancelled")

    print("Moves and checkmate")
    game = new_game(a, b, base_ms=180000, increment_ms=2000)
    g = a.game(game)
    check("accepted game is active with clocks",
          g["status"] == "active" and g["white_ms"] == 180000, g)
    _, answer = b.move(game, "e7e5", 0)
    check("black cannot move first", answer.get("result") == "not_your_turn", answer)
    status, answer = a.move(game, "e2e5", 0)
    check("illegal move refused", status == 422, answer)
    status, answer = a.move(game, "e2e4", 0)
    check("legal move saved", answer.get("result") == "ok", answer)
    _, answer = a.move(game, "d2d4", 0)
    check("old position refused", answer.get("result") == "stale", answer)
    status, answer = call("POST", "/functions/v1/game",
                          {"game_id": game, "uci": "e7e5", "ply": 1},
                          b.token + "x")
    check("bad login token refused", status == 401, answer)
    time.sleep(1.2)
    _, answer = b.move(game, "e7e5", 1)
    g = a.game(game)
    check("black's clock ran and got the increment",
          176000 < g["black_ms"] < 181500, g["black_ms"])
    check("white's clock did not run before the first move",
          g["white_ms"] == 180000, g["white_ms"])
    _, ok = b.rpc("send_reaction", p_game=game, p_body="Good luck!")
    check("reaction sent", ok is True, ok)
    _, bad = b.rpc("send_reaction", p_game=game, p_body="free text")
    check("free text refused", bad is False, bad)
    _, reactions = a.select(f"game_reactions?game_id=eq.{game}&select=body")
    check("opponent sees reaction", reactions == [{"body": "Good luck!"}], reactions)
    _, before = a.select(f"profiles?id=in.({a.id},{b.id})&select=id,rating")
    for ply, uci in [(2, "f1c4"), (3, "b8c6"), (4, "d1h5"), (5, "g8f6"),
                     (6, "h5f7")]:
        player = a if ply % 2 == 0 else b
        _, answer = player.move(game, uci, ply)
    g = a.game(game)
    check("scholar's mate ends the game",
          g["status"] == "finished" and g["result"] == "1-0"
          and g["reason"] == "checkmate", {k: g[k] for k in
                                           ("status", "result", "reason")})
    check("rating changes saved",
          g["white_rating_change"] > 0 > g["black_rating_change"],
          (g["white_rating_change"], g["black_rating_change"]))
    _, after = a.select(f"profiles?id=in.({a.id},{b.id})&select=id,rating,games")
    rating = {r["id"]: r["rating"] for r in before}
    check("winner's rating went up",
          next(r["rating"] for r in after if r["id"] == a.id) > rating[a.id],
          after)
    _, answer = b.move(game, "a7a6", 7)
    check("no moves after the end", answer.get("result") == "not_active", answer)

    print("Draws, resigning, aborting")
    game = new_game(a, b)
    play(a, b, game, ["d2d4", "d7d5"])
    a.rpc("offer_draw", p_game=game)
    check("draw offer stored", b.game(game)["draw_offer_by"] == a.id)
    b.rpc("answer_draw", p_game=game, p_accept=False)
    check("draw declined", b.game(game)["draw_offer_by"] is None)
    a.rpc("offer_draw", p_game=game)
    a.rpc("answer_draw", p_game=game, p_accept=True)
    check("cannot accept own offer", a.game(game)["status"] == "active")
    b.rpc("answer_draw", p_game=game, p_accept=True)
    g = a.game(game)
    check("draw agreed", g["result"] == "1/2-1/2" and g["reason"] == "agreement",
          g["reason"])

    game = new_game(a, b)
    play(a, b, game, ["g1f3", "g8f6", "g2g3"])
    _, aborted = b.rpc("abort_game", p_game=game)
    check("cannot abort after both moved", aborted is False, aborted)
    b.rpc("resign", p_game=game)
    g = a.game(game)
    check("resign: white wins", g["result"] == "1-0"
          and g["reason"] == "resignation", g["reason"])

    game = new_game(a, b)
    play(a, b, game, ["e2e4"])
    _, aborted = b.rpc("abort_game", p_game=game)
    check("abort before both moved", aborted is True
          and a.game(game)["status"] == "aborted", aborted)

    print("Promotion")
    game = new_game(a, b)
    status, answer = play(a, b, game, [
        "a2a4", "b7b5", "a4b5", "a7a6", "b5a6", "c8b7", "a6b7", "h7h6",
        "b7a8n"])
    g = a.game(game)
    check("under-promotion to a knight", status == 200
          and g["fen"].startswith("N"), (answer, g["fen"]))
    b.rpc("resign", p_game=game)

    print("Security")
    status, body = a.rpc("finish_game", p_game=game, p_result="1-0",
                         p_reason="checkmate", p_actor=a.id)
    check("players cannot call server-only functions", status >= 400, body)
    status, body = call("POST", "/rest/v1/games",
                        {"white": a.id, "black": b.id, "created_by": a.id},
                        a.token)
    check("players cannot write games directly", status >= 400, body)
    status, body = call("PATCH", f"/rest/v1/profiles?id=eq.{a.id}",
                        {"rating": 3000}, a.token)
    _, me = a.select(f"profiles?id=eq.{a.id}&select=rating")
    check("players cannot change their rating", me[0]["rating"] != 3000, me)

    if "--timeout" in sys.argv:
        print("Time-out (about a minute)")
        game = new_game(a, b, base_ms=60000)
        play(a, b, game, ["e2e4"])
        _, left = a.rpc("claim_timeout", p_game=game)
        check("clock still running", left > 50000, left)
        time.sleep(61)
        _, left = a.rpc("claim_timeout", p_game=game)
        g = a.game(game)
        check("black lost on time", left == 0 and g["result"] == "1-0"
              and g["reason"] == "timeout", (left, g["result"], g["reason"]))

    print()
    if failures:
        sys.exit(f"{len(failures)} failed: {', '.join(failures)}")
    print("All live checks passed.")


if __name__ == "__main__":
    main()
