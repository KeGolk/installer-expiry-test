#!/usr/bin/env python3
"""Reads results.tsv, checks the installers with a known answer first, then says what the others did.

Usage: python3 judge.py today | 2027-02-02 | 2027-04-06
Ends with code 1 when a known answer came out wrong: then the run proves nothing.
"""
import csv
import sys

KIND = {
    'old-stamped': 'old authority, time stamp',
    'old-stamped-ended': 'old authority, time stamp, own certificate already ended',
    'old-unstamped': 'old authority, no time stamp',
    'old-unstamped-ended': 'old authority, no time stamp, own certificate already ended',
    'new': 'new authority',
    'unsigned': 'not signed (made here)',
    'not-a-package': 'not a package (made here)',
}
WORD = {True: 'yes', False: 'no', None: 'could not tell'}


def installs(row):
    """Did Apple's installer command finish without an error?"""
    return None if row['installer_code'] == '-' else row['installer_code'] == '0'


def accepted(row):
    """Did Gatekeeper accept the file?"""
    return {'accepted': True, 'rejected': False}.get(row['spctl'].split(' ')[0])


def known_answers(rows, day):
    """The checks that must come out right before anything else counts."""
    later = day != 'today'

    def every(kind, test):
        some = [r for r in rows if r['kind'] == kind]
        return bool(some) and all(test(r) for r in some)

    def refused(r):
        return installs(r) is False or accepted(r) is False

    def fine(r):
        return installs(r) is True and accepted(r) is True

    def as_listed(r):
        if not r['kind'].startswith(('old', 'new')):
            return True
        ends = r['ends'].split(' ')
        old = len(ends) == 2 and ends[1] == '2027-02-01'
        return len(ends) == 2 and old == r['kind'].startswith('old') and (
            r['kind'] == 'new' or (r['time_stamp'] != 'no') == r['kind'].startswith('old-stamped'))

    tried = [r for r in rows if r['clock_before'] != '-']
    clock = [r[k] for r in tried for k in ('clock_before', 'clock_after')]
    return [
        (f'the clock showed {day if later else "the real date"} before and after every check',
         bool(clock) and all(c.startswith(day) if later else c < '2027-01-31' for c in clock)),
        ('authority and time stamp of every installer are as listed', bool(tried) and all(as_listed(r) for r in tried)),
        ('new authority: installs, and Gatekeeper accepts it', every('new', fine)),
        ('old authority, no time stamp: ' + ('refused after the end' if later else 'still fine today'),
         every('old-unstamped', refused if later else fine)),
        ('old authority, no time stamp, already ended: refused', every('old-unstamped-ended', refused)),
        ('not signed: Gatekeeper refuses it', every('unsigned', lambda r: accepted(r) is False)),
        ('not a package: does not install', every('not-a-package', lambda r: installs(r) is False)),
    ]


def report(rows, day, macos):
    """Returns the report as text, and whether the run counts."""
    known = known_answers(rows, day)
    good = all(ok for _, ok in known)
    out = [f'## macOS {macos}, clock: {day}', '',
           '| Installer | Kind | Installs from the command line | Gatekeeper accepts it | Time stamp | Ticket attached |',
           '|---|---|---|---|---|---|']
    out += [f"| {r['name']} | {KIND.get(r['kind'], r['kind'])} | {WORD[installs(r)]} | {WORD[accepted(r)]} | {r['time_stamp']} | {r['stapled']} |"
            for r in rows]
    out += ['', '**Known answers**', '']
    out += [f"- {'right' if ok else 'WRONG'}: {text}" for text, ok in known]
    out += ['', 'All known answers are right, so this run counts.' if good
            else 'A known answer is wrong, so this run proves nothing.', '',
            '**What the tools said**', '', '| Installer | Clock | pkgutil | spctl | installer |', '|---|---|---|---|---|']
    out += ['| ' + ' | '.join(r[k].replace('|', '/') for k in ('name', 'clock_before', 'pkgutil', 'spctl', 'installer_said')) + ' |'
            for r in rows]
    return '\n'.join(out) + '\n', good


if __name__ == '__main__':
    with open('results.tsv', encoding='utf-8') as f:
        found = list(csv.DictReader(f, delimiter='\t', quoting=csv.QUOTE_NONE))
    with open('out/macos.txt', encoding='utf-8') as f:
        version = f.read().strip()
    text, counts = report(found, sys.argv[1], version)
    print(text)
    sys.exit(0 if counts else 1)
