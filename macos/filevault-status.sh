#!/bin/bash
# Intune macOS custom attribute / shell script: FileVault status.
# Output (single line) appears in Intune > Devices > macOS > Custom attributes.
# Never prints recovery keys.

set -u

status=$(/usr/bin/fdesetup status 2>/dev/null)

if echo "$status" | grep -q "FileVault is On"; then
    if /usr/bin/fdesetup haspersonalrecoverykey 2>/dev/null | grep -q "true"; then
        echo "On (personal recovery key present)"
    else
        echo "On (NO personal recovery key - escrow will fail)"
    fi
elif echo "$status" | grep -q "Encryption in progress"; then
    echo "Encrypting"
elif echo "$status" | grep -q "Deferred"; then
    echo "Deferred (enables at next logout)"
else
    echo "Off"
fi
exit 0
