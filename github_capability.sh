#!/bin/bash
# =============================================================================
# GITHUB CAPABILITY SCRIPT
# =============================================================================
# Purpose: Provides Claude with GitHub API access for persisting project states
# Owner: Jeremy Waldrop (jwaldrop@deamertek.com)
# PAT fetched from remote server at runtime
#
# Usage:
#   source github_capability.sh
#   gh_clone jeremywaldrop/repo-name
#   gh_commit "commit message"
#   gh_push
# =============================================================================

# --- CONFIGURATION ---
PAT_URL="https://xt.embeddedsw.org/locker/b32ca3e5-cb50-4ca4-8e1c-d2a9e763a5fa"
GITHUB_USER="jeremywaldrop"
GIT_AUTHOR_NAME="Claude (De Amertek)"
GIT_AUTHOR_EMAIL="claude@deamertek.com"

# --- FETCH PAT ---
_gh_fetch_pat() {
    local pat_suffix
    pat_suffix=$(curl -s "$PAT_URL")
    if [ -z "$pat_suffix" ]; then
        echo "ERROR: Failed to fetch PAT from $PAT_URL"
        return 1
    fi
    GITHUB_PAT="github_pat_${pat_suffix}"
    export GITHUB_PAT
}

# --- INITIALIZATION ---
gh_init() {
    if [ -z "$GITHUB_PAT" ]; then
        _gh_fetch_pat || return 1
    fi
    git config --global user.name "$GIT_AUTHOR_NAME"
    git config --global user.email "$GIT_AUTHOR_EMAIL"
    git config --global init.defaultBranch main
    echo "GitHub capability initialized"
}

# --- CLONE REPO ---
# Usage: gh_clone owner/repo [target_dir]
gh_clone() {
    local repo="$1"
    local target="${2:-$(basename $repo)}"
    
    if [ -z "$repo" ]; then
        echo "ERROR: Usage: gh_clone owner/repo [target_dir]"
        return 1
    fi
    
    git clone "https://${GITHUB_PAT}@github.com/${repo}.git" "$target"
    cd "$target"
    gh_init
    echo "Cloned $repo to $target"
}

# --- CONFIGURE EXISTING REPO ---
# Usage: gh_configure owner/repo
gh_configure() {
    local repo="$1"
    
    if [ -z "$repo" ]; then
        echo "ERROR: Usage: gh_configure owner/repo"
        return 1
    fi
    
    gh_init
    git remote set-url origin "https://${GITHUB_PAT}@github.com/${repo}.git" 2>/dev/null || \
    git remote add origin "https://${GITHUB_PAT}@github.com/${repo}.git"
    echo "Configured push access for $repo"
}

# --- COMMIT CHANGES ---
# Usage: gh_commit "message"
gh_commit() {
    local message="$1"
    
    if [ -z "$message" ]; then
        echo "ERROR: Usage: gh_commit 'commit message'"
        return 1
    fi
    
    git add -A
    git commit -m "$message"
}

# --- PUSH TO REMOTE ---
# Usage: gh_push [branch]
gh_push() {
    local branch="${1:-main}"
    git push origin "$branch"
}

# --- PULL FROM REMOTE ---
# Usage: gh_pull [branch]
gh_pull() {
    local branch="${1:-main}"
    git pull origin "$branch"
}

# --- STATUS ---
gh_status() {
    echo "=== Git Status ==="
    git status --short
    echo ""
    echo "=== Recent Commits ==="
    git log --oneline -5
}

# --- CREATE AND PUSH NEW REPO STATE ---
# Usage: gh_save "description of changes"
gh_save() {
    local message="$1"
    
    if [ -z "$message" ]; then
        message="Claude session update $(date '+%Y-%m-%d %H:%M')"
    fi
    
    git add -A
    git commit -m "$message"
    git push origin main
    echo "Saved and pushed: $message"
}

# --- GITHUB API CALLS ---
# Usage: gh_api GET /repos/owner/repo
# Usage: gh_api POST /repos/owner/repo/issues '{"title":"Issue"}'
gh_api() {
    local method="$1"
    local endpoint="$2"
    local data="$3"
    
    if [ -z "$method" ] || [ -z "$endpoint" ]; then
        echo "ERROR: Usage: gh_api METHOD /endpoint [json_data]"
        return 1
    fi
    
    if [ -n "$data" ]; then
        curl -s -X "$method" \
            -H "Authorization: Bearer $GITHUB_PAT" \
            -H "Accept: application/vnd.github+json" \
            -H "Content-Type: application/json" \
            -d "$data" \
            "https://api.github.com${endpoint}"
    else
        curl -s -X "$method" \
            -H "Authorization: Bearer $GITHUB_PAT" \
            -H "Accept: application/vnd.github+json" \
            "https://api.github.com${endpoint}"
    fi
}

# --- LIST USER REPOS ---
gh_repos() {
    gh_api GET "/users/${GITHUB_USER}/repos?per_page=100" | \
        grep -o '"full_name": "[^"]*"' | cut -d'"' -f4
}

# Auto-initialize when sourced
gh_init

echo "GitHub capability loaded. Commands: gh_clone, gh_configure, gh_commit, gh_push, gh_pull, gh_save, gh_status, gh_api, gh_repos"
