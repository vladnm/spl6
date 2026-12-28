#!/bin/bash

# Directory of the script
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# Project root directory (parent of scripts)
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

# Help message
show_help() {
    echo "Process Library CLI"
    echo
    echo "Usage: ./process_cli.sh <domain|list|all|help>"
    echo
    echo "Commands:"
    echo "  <domain>   - Run a session for the named process domain"
    echo "  list       - List all available process domains"
    echo "  all        - Run sessions for all domains"
    echo "  help       - Show this help message"
    echo
}

# Delegate to the Prolog runner CLI
run_prolog() {
    local arg="$1"
    swipl -q "$ROOT_DIR/scripts/process_runner.pl" -- "$arg"
}

# Handle commands
case "$1" in
    "help"|"")
        show_help
        ;;
    *)
        run_prolog "$1"
        ;;
esac
