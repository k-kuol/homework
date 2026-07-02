#!/usr/bin/env bash
# =============================================================================
# SSH Cryptography — Write-up
# =============================================================================
#
# 1. ASYMMETRIC CRYPTOGRAPHY — Authentication
#
# SSH uses asymmetric (public-key) cryptography during the authentication phase
# to verify the identity of a client without transmitting a password.
#
# How it works:
#   - A key pair is generated: a private key (kept secret on the client) and a
#     public key (placed on the server in ~/.ssh/authorized_keys).
#   - When a client connects, the server issues a random challenge encrypted
#     with the client's public key.
#   - Only the client holding the matching private key can decrypt and respond.
#   - The server verifies the response — if it matches, the client is authenticated.
#
# Algorithms: RSA, ECDSA, or Ed25519 (Ed25519 is the modern recommended choice).
#
# Why asymmetric here:
#   - The private key never leaves the client — nothing sensitive is transmitted.
#   - An attacker intercepting the handshake cannot derive the private key from
#     the public key or the challenge/response exchange.
#
# -----------------------------------------------------------------------------
#
# 2. SYMMETRIC CRYPTOGRAPHY — Session Security
#
# Once authentication is complete, SSH switches to symmetric encryption for all
# data transfer. This is the session encryption phase.
#
# Why the switch:
#   Asymmetric encryption is too slow for bulk data. Symmetric encryption is
#   orders of magnitude faster and suitable for a continuous data stream.
#
# How it works:
#   - A Diffie-Hellman (or ECDH) key exchange lets both sides independently
#     derive the same shared secret without ever transmitting it.
#   - That shared secret generates session keys used to encrypt all traffic.
#
# Common ciphers:
#   - AES-128/256-CTR  — widely used, fast and secure
#   - AES-128/256-GCM  — encryption + integrity in one pass
#   - ChaCha20-Poly1305 — preferred where AES hardware acceleration is absent
#
# Integrity is guaranteed via HMAC or AEAD modes (GCM, Poly1305).
#
# =============================================================================
# Script — Configure web-01, web-02, lb-01 to use private key auth only
# =============================================================================

SERVERS=("192.168.1.10" "192.168.1.11" "192.168.1.12")

SSH_USER="ubuntu"
SSH_KEY="$HOME/.ssh/id_ed25519"

configure_server() {
    local server="$1"
    echo "Configuring $server..."

    # Copy local public key to the server (uses pass123 for this one-time setup)
    ssh-copy-id -i "${SSH_KEY}.pub" -o StrictHostKeyChecking=no "${SSH_USER}@${server}"

    # Disable password auth, enable pubkey auth, restart sshd
    ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "${SSH_USER}@${server}" bash <<'EOF'
        sudo sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
        sudo sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config
        sudo systemctl restart sshd
        echo "Done: $(hostname)"
EOF
}

for server in "${SERVERS[@]}"; do
    configure_server "$server"
done
