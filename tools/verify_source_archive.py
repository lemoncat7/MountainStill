#!/usr/bin/env python3
"""Verify source ZIP Python tests against an exact Git commit, not packaging lists."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import zipfile
from release_file_policy import exclusion_reason

ANALYZER = 'tools/qa_analyze_continuous_capture.py'
PREFIX = 'MountainStill/'

def git_files(repo, ref):
    commit = subprocess.check_output(['git', 'rev-parse', '--verify', ref + '^{commit}'], cwd=repo, text=True).strip()
    names = subprocess.check_output(['git', 'ls-tree', '-rz', '--name-only', commit, '--', 'tests/', ANALYZER], cwd=repo).decode().split('\0')
    selected = [n for n in names if n and (n == ANALYZER or n.startswith('tests/') and n.endswith('.py'))]
    return commit, {n: subprocess.check_output(['git', 'show', commit + ':' + n], cwd=repo) for n in selected}

def verify(archive, repo, ref='HEAD'):
    commit, tracked = git_files(repo, ref)
    if ANALYZER not in tracked or not any(n.startswith('tests/') for n in tracked):
        raise ValueError('Git reference lacks required analyzer or Python tests')
    excluded = {n: reason for n in tracked if (reason := exclusion_reason(n))}
    expected = {n: data for n, data in tracked.items() if n not in excluded}
    with zipfile.ZipFile(archive) as z:
        names = z.namelist()
        if len(names) != len(set(names)):
            raise ValueError('Duplicate ZIP member')
        for name in names:
            if not name.startswith(PREFIX):
                raise ValueError('Unexpected archive root: ' + name)
            relative = name[len(PREFIX):]
            if not relative and name.endswith('/'):
                continue
            if '\\' in relative or PurePosixPath(relative).as_posix() != relative.rstrip('/'):
                raise ValueError('Noncanonical archive path: ' + name)
            if reason := exclusion_reason(relative):
                raise ValueError('Excluded ZIP member: ' + name + ' (' + reason + ')')
        actual_tests = {n[len(PREFIX):] for n in names if n.startswith(PREFIX + 'tests/') and n.endswith('.py')}
        expected_tests = {n for n in expected if n.startswith('tests/')}
        if actual_tests != expected_tests:
            raise ValueError('Python test paths differ: missing=' + repr(sorted(expected_tests - actual_tests)) + ' extra=' + repr(sorted(actual_tests - expected_tests)))
        for name, data in expected.items():
            if PREFIX + name not in names or z.read(PREFIX + name) != data:
                raise ValueError('Missing or changed Git bytes: ' + name)
        if bad := z.testzip():
            raise ValueError('ZIP CRC failure: ' + bad)
    return {'commit': commit, 'python_tests': len(expected_tests), 'verified': {n: hashlib.sha256(data).hexdigest() for n, data in expected.items()}, 'reviewed_policy_exclusions': excluded}

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--ref', default='HEAD')
    args = parser.parse_args()
    print(json.dumps(verify(args.archive, args.repo, args.ref), indent=2))
