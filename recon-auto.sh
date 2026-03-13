#!/usr/bin/env bash

set -euo pipefail

INPUT_FILE="input/domains.txt"
OUTPUT_DIR="output"
LOG_DIR="logs"
LOG_FILE="$LOG_DIR/recon.log"

ALL_SUBS_FILE="$OUTPUT_DIR/all_subs.txt"
LIVE_FILE="$OUTPUT_DIR/live.txt"
TMP_SUBS_FILE="$OUTPUT_DIR/.tmp_subs.txt"
TMP_LIVE_FILE="$OUTPUT_DIR/.tmp_live.txt"

timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

log() {
    local level="$1"
    local message="$2"
    echo "[$(timestamp)] [$level] $message" | tee -a "$LOG_FILE"
}

cleanup() {
    rm -f "$TMP_SUBS_FILE" "$TMP_LIVE_FILE"
}
trap cleanup EXIT

error_exit() {
    log "ERROR" "$1"
    exit 1
}

check_dependency() {
    local tool="$1"
    command -v "$tool" >/dev/null 2>&1 || error_exit "Tool '$tool' tidak ditemukan. Install dulu."
}

init() {
    mkdir -p "$OUTPUT_DIR" "$LOG_DIR"
    touch "$LOG_FILE" "$ALL_SUBS_FILE" "$LIVE_FILE"

    [[ -f "$INPUT_FILE" ]] || error_exit "File input tidak ditemukan: $INPUT_FILE"
    [[ -s "$INPUT_FILE" ]] || error_exit "File input kosong: $INPUT_FILE"

    check_dependency "subfinder"
    check_dependency "httpx"
    check_dependency "anew"
    check_dependency "sort"
    check_dependency "sed"
    check_dependency "grep"

    log "INFO" "Inisialisasi selesai."
}

prepare_domains() {
    local cleaned_file="$OUTPUT_DIR/.domains_clean.txt"

    sed 's/\r$//' "$INPUT_FILE" \
        | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' \
        | grep -v '^[[:space:]]*$' \
        | grep -v '^#' \
        | sort -u > "$cleaned_file"

    [[ -s "$cleaned_file" ]] || error_exit "Tidak ada domain valid setelah dibersihkan."

    echo "$cleaned_file"
}

enumerate_subdomains() {
    local domains_file="$1"

    : > "$TMP_SUBS_FILE"

    while IFS= read -r domain; do
        log "INFO" "Menjalankan subfinder untuk domain: $domain"

        if subfinder -d "$domain" -silent >> "$TMP_SUBS_FILE" 2>>"$LOG_FILE"; then
            log "INFO" "Subfinder selesai untuk: $domain"
        else
            log "WARN" "Subfinder gagal atau tidak ada hasil untuk: $domain"
        fi
    done < "$domains_file"

    if [[ ! -s "$TMP_SUBS_FILE" ]]; then
        log "WARN" "Tidak ada subdomain yang ditemukan."
        return 0
    fi

    sort -u "$TMP_SUBS_FILE" | anew "$ALL_SUBS_FILE" >>"$LOG_FILE" 2>&1 || true
    log "INFO" "Subdomain unik disimpan ke: $ALL_SUBS_FILE"
}

probe_live_hosts() {
    if [[ ! -s "$ALL_SUBS_FILE" ]]; then
        log "WARN" "File $ALL_SUBS_FILE kosong. Probing dilewati."
        return 0
    fi

    log "INFO" "Menjalankan httpx untuk cek host hidup."

    if httpx -l "$ALL_SUBS_FILE" -silent -threads 50 -timeout 10 > "$TMP_LIVE_FILE" 2>>"$LOG_FILE"; then
        if [[ -s "$TMP_LIVE_FILE" ]]; then
            sort -u "$TMP_LIVE_FILE" | anew "$LIVE_FILE" >>"$LOG_FILE" 2>&1 || true
            log "INFO" "Live hosts disimpan ke: $LIVE_FILE"
        else
            log "WARN" "Tidak ada host aktif."
        fi
    else
        log "WARN" "httpx error saat probing."
    fi
}

print_summary() {
    local sub_count live_count
    sub_count=$(wc -l < "$ALL_SUBS_FILE" 2>/dev/null || echo 0)
    live_count=$(wc -l < "$LIVE_FILE" 2>/dev/null || echo 0)

    log "INFO" "Recon selesai."
    log "INFO" "Total subdomain unik: $sub_count"
    log "INFO" "Total live host unik: $live_count"

    echo
    echo "========== HASIL =========="
    echo "All subdomains : $ALL_SUBS_FILE ($sub_count entries)"
    echo "Live hosts     : $LIVE_FILE ($live_count entries)"
    echo "Logs           : $LOG_FILE"
    echo "==========================="
}

main() {
    log "INFO" "Recon automation dimulai."
    init
    domains_file=$(prepare_domains)
    enumerate_subdomains "$domains_file"
    probe_live_hosts
    print_summary
}

main "$@"
