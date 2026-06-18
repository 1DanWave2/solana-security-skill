#!/bin/bash

# Solana Security Skill - Installer for Claude Code
# Installs the solana-security skill (and optional agents/commands/rules/CLAUDE.md)
# into a personal (~/.claude) or project (./.claude) location.

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_NAME="solana-security"
SOURCE_SKILL="$SCRIPT_DIR/skill"

print_banner() {
    echo ""
    echo -e "${MAGENTA}+=============================================================+${NC}"
    echo -e "${MAGENTA}|${NC}   ${WHITE}Solana Security Skill for Claude Code${NC}                     ${MAGENTA}|${NC}"
    echo -e "${MAGENTA}|${NC}   ${CYAN}Pre-audit security review for Solana programs${NC}             ${MAGENTA}|${NC}"
    echo -e "${MAGENTA}|${NC}   ${YELLOW}DanWave  (github.com/1DanWave2)  -  MIT${NC}                    ${MAGENTA}|${NC}"
    echo -e "${MAGENTA}+=============================================================+${NC}"
    echo ""
}

print_help() {
    echo "Solana Security Skill Installer"
    echo ""
    echo "Usage: ./install.sh [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --personal     Install to ~/.claude (default)"
    echo "  --project      Install to ./.claude in the current directory"
    echo "  --path <dir>   Install under a custom .claude base directory"
    echo "  -y, --yes      Skip the confirmation prompt"
    echo "  -h, --help     Show this help"
    echo ""
    echo "Installs:"
    echo "  - skill/        -> <base>/skills/solana-security/"
    echo "  - agents/       -> <base>/agents/"
    echo "  - commands/     -> <base>/commands/"
    echo "  - rules/        -> <base>/rules/"
    echo "  - CLAUDE.md     -> <base>/CLAUDE.md (backed up if present)"
    echo ""
}

# Defaults
BASE_DIR="$HOME/.claude"
SKIP_CONFIRM=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --personal) BASE_DIR="$HOME/.claude"; shift ;;
        --project)  BASE_DIR="$(pwd)/.claude"; shift ;;
        --path)     BASE_DIR="$2/.claude"; shift 2 ;;
        -y|--yes)   SKIP_CONFIRM=true; shift ;;
        -h|--help)  print_help; exit 0 ;;
        *) echo "Unknown option: $1"; echo "Use --help for usage."; exit 1 ;;
    esac
done

SKILL_PATH="$BASE_DIR/skills/$SKILL_NAME"
CLAUDE_MD_PATH="$BASE_DIR/CLAUDE.md"

print_banner

echo -e "${WHITE}This will install:${NC}"
echo -e "  ${BLUE}*${NC} skill    -> ${CYAN}$SKILL_PATH${NC}"
echo -e "  ${BLUE}*${NC} agents   -> ${CYAN}$BASE_DIR/agents/${NC}"
echo -e "  ${BLUE}*${NC} commands -> ${CYAN}$BASE_DIR/commands/${NC}"
echo -e "  ${BLUE}*${NC} rules    -> ${CYAN}$BASE_DIR/rules/${NC}"
echo -e "  ${BLUE}*${NC} CLAUDE.md-> ${CYAN}$CLAUDE_MD_PATH${NC}"
echo ""

if [ "$SKIP_CONFIRM" = false ]; then
    read -p "Proceed with installation? [Y/n] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Nn]$ ]]; then
        echo -e "${YELLOW}Installation cancelled${NC}"
        exit 0
    fi
fi

mkdir -p "$BASE_DIR/skills" "$BASE_DIR/agents" "$BASE_DIR/commands" "$BASE_DIR/rules"

# Skill
echo -e "${CYAN}[1/5]${NC} Installing skill..."
if [ -d "$SKILL_PATH" ]; then
    echo -e "  ${YELLOW}->${NC} Removing existing installation"
    rm -rf "$SKILL_PATH"
fi
cp -r "$SOURCE_SKILL" "$SKILL_PATH"
echo -e "  ${GREEN}OK${NC} $SKILL_PATH"

# Agents
echo -e "${CYAN}[2/5]${NC} Installing agents..."
cp -r "$SCRIPT_DIR/agents/." "$BASE_DIR/agents/" 2>/dev/null || true
echo -e "  ${GREEN}OK${NC} $BASE_DIR/agents/"

# Commands
echo -e "${CYAN}[3/5]${NC} Installing commands..."
cp -r "$SCRIPT_DIR/commands/." "$BASE_DIR/commands/" 2>/dev/null || true
echo -e "  ${GREEN}OK${NC} $BASE_DIR/commands/"

# Rules
echo -e "${CYAN}[4/5]${NC} Installing rules..."
cp -r "$SCRIPT_DIR/rules/." "$BASE_DIR/rules/" 2>/dev/null || true
echo -e "  ${GREEN}OK${NC} $BASE_DIR/rules/"

# CLAUDE.md
echo -e "${CYAN}[5/5]${NC} Installing CLAUDE.md..."
if [ -f "$CLAUDE_MD_PATH" ]; then
    echo -e "  ${YELLOW}->${NC} Backing up existing CLAUDE.md"
    cp "$CLAUDE_MD_PATH" "$CLAUDE_MD_PATH.backup"
fi
cp "$SCRIPT_DIR/CLAUDE.md" "$CLAUDE_MD_PATH"
echo -e "  ${GREEN}OK${NC} $CLAUDE_MD_PATH"

echo ""
echo -e "${GREEN}Installation complete.${NC}"
echo ""
echo -e "${CYAN}Try asking Claude:${NC}"
echo -e "  ${BLUE}*${NC} \"Run a pre-audit security review on this Anchor program\""
echo -e "  ${BLUE}*${NC} \"Build a threat model for my Solana lending program\""
echo -e "  ${BLUE}*${NC} \"Check this program for missing signer and owner checks\""
echo ""
