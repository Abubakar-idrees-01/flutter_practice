// Checks and saves one move in an online game.
//
// The app calls this with the player's login token and
//   { "game_id": "...", "uci": "e2e4", "ply": 0 }
// where ply is how many moves the app has seen (so a move made on an old
// position is refused). The move is checked with chess.js against every move
// so far; checkmate and draws are worked out here too. The database function
// apply_move then saves it, runs the clock and ends the game if needed, all
// under one lock.
//
// Answers: { "result": "ok" | "flagged" | "stale" | "not_your_turn" |
// "not_active" } or { "error": "..." } with a 4xx status.

import { createClient } from "npm:@supabase/supabase-js@2";
import { Chess } from "npm:chess.js@1";

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  (Deno.env.get("SUPABASE_SECRET_KEY") ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"))!,
  { auth: { persistSession: false } },
);

const UCI = /^[a-h][1-8][a-h][1-8][qrbn]?$/;

function reply(body: unknown, status = 200): Response {
  return Response.json(body, { status });
}

function toMove(uci: string) {
  return {
    from: uci.slice(0, 2),
    to: uci.slice(2, 4),
    promotion: uci.length > 4 ? uci[4] : undefined,
  };
}

// chess.js 1.x throws on an illegal move; older versions return null.
function tryMove(chess: Chess, uci: string): boolean {
  try {
    return chess.move(toMove(uci)) != null;
  } catch {
    return false;
  }
}

// Same order as the app's ChessGame._positionOutcome.
function outcome(chess: Chess, mover: "w" | "b") {
  if (chess.isCheckmate()) {
    return { result: mover === "w" ? "1-0" : "0-1", reason: "checkmate" };
  }
  if (chess.isStalemate()) return { result: "1/2-1/2", reason: "stalemate" };
  if (chess.isInsufficientMaterial()) {
    return { result: "1/2-1/2", reason: "insufficientMaterial" };
  }
  if (chess.isThreefoldRepetition()) {
    return { result: "1/2-1/2", reason: "threefoldRepetition" };
  }
  const halfMoves = parseInt(chess.fen().split(" ")[4] ?? "0", 10);
  if (halfMoves >= 100) return { result: "1/2-1/2", reason: "fiftyMoveRule" };
  return { result: null, reason: null };
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return reply({ error: "method" }, 405);

  const token = (request.headers.get("Authorization") ?? "")
    .replace(/^Bearer\s+/i, "");
  const { data: auth, error: authError } = await supabase.auth.getUser(token);
  if (authError || !auth.user) return reply({ error: "not_signed_in" }, 401);
  const userId = auth.user.id;

  let body: { game_id?: unknown; uci?: unknown; ply?: unknown };
  try {
    body = await request.json();
  } catch {
    return reply({ error: "bad_request" }, 400);
  }
  const { game_id: gameId, uci, ply } = body;
  if (
    typeof gameId !== "string" || typeof uci !== "string" ||
    !UCI.test(uci) || typeof ply !== "number" || !Number.isInteger(ply)
  ) {
    return reply({ error: "bad_request" }, 400);
  }

  const { data: game, error } = await supabase
    .from("games")
    .select("status, white, black, start_fen, moves, ply")
    .eq("id", gameId)
    .maybeSingle();
  if (error) {
    console.error("Loading the game failed:", error.message);
    return reply({ error: "server" }, 500);
  }
  if (!game || (game.white !== userId && game.black !== userId)) {
    return reply({ error: "not_found" }, 404);
  }
  if (game.status !== "active") return reply({ result: "not_active" });
  if (game.ply !== ply) return reply({ result: "stale" });

  const chess = new Chess(game.start_fen);
  for (const played of game.moves as string[]) {
    if (!tryMove(chess, played)) {
      console.error(`Stored move ${played} does not replay in ${gameId}`);
      return reply({ error: "server" }, 500);
    }
  }
  const mover = chess.turn();
  if ((mover === "w") !== (game.white === userId)) {
    return reply({ result: "not_your_turn" });
  }
  if (!tryMove(chess, uci)) return reply({ error: "illegal" }, 422);

  const end = outcome(chess, mover);
  const { data: result, error: saveError } = await supabase.rpc("apply_move", {
    p_game: gameId,
    p_actor: userId,
    p_ply: ply,
    p_uci: uci,
    p_fen: chess.fen(),
    p_result: end.result,
    p_reason: end.reason,
  });
  if (saveError) {
    console.error("apply_move failed:", saveError.message);
    return reply({ error: "server" }, 500);
  }
  return reply({ result });
});
