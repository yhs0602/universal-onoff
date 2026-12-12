#!/usr/bin/env python3
"""Temporarily switch Universal Control OFF/ON, then restore its original value."""
import json
import pathlib
import subprocess
import sys
import time

binary = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.build/research/uvc-settings-poc').resolve()

def invoke(command):
    result = subprocess.run([str(binary), command], capture_output=True, text=True, timeout=10)
    if result.returncode:
        raise RuntimeError(f'{command}: exit {result.returncode}: {result.stderr or result.stdout}')
    return json.loads(result.stdout)

original = invoke('status')['after']
samples = {'original': original, 'steps': []}
try:
    for command, desired in [('off', False), ('on', True)]:
        invoke(command)
        time.sleep(1)
        observed = invoke('status')['after']  # Independent process, not a cached getter.
        samples['steps'].append({'command': command, 'fresh_process': observed})
        if observed['enabled'] != desired:
            raise RuntimeError(f'{command}: independent readback did not match')
        for key in ['automation', 'magicEdgesEnabled']:
            if observed[key] != original[key]:
                raise RuntimeError(f'{command}: unexpected change to {key}')
finally:
    invoke('on' if original['enabled'] else 'off')
    restored = invoke('status')['after']
    samples['restored'] = restored
    samples['restoration_verified'] = restored == original
    print(json.dumps(samples, ensure_ascii=False, indent=2))
    if restored != original:
        raise RuntimeError('Original settings were not restored')
