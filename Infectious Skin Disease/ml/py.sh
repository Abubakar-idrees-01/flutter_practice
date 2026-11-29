#!/usr/bin/env bash
# Runs a script with the Python that has TensorFlow.
# On this laptop that is the existing Summer_Grow env; set SS_PYTHON to use another.
PY="${SS_PYTHON:-/media/abubakar/study material/Summer_Grow/ai-env/bin/python}"
cd "$(dirname "$0")" && exec "$PY" "$@"
