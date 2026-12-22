#!/usr/bin/env python3
"""Reads results.tsv, checks the known answers first, then says what the installer command did.

Usage: python3 judge.py today | 2027-02-02 | 2027-04-06
Ends with code 1 when a known answer came out wrong: then the run proves nothing.
"""
import csv
import sys
from datetime import date, datetime, timedelta, timezone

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


def dates(day, real=None):
    """The dates the clock may show. Nobody moves it for "today", but a run may pass midnight."""
    if day != 'today':
        return (day,)
    now = date.fromisoformat(real) if real else datetime.now(timezone.utc).date()
    return str(now), str(now - timedelta(days=1))


def installs(row):
    """Did Apple's installer command finish without an error?"""
    return None if row['installer_code'] == '-' else row['installer_code'] == '0'


def accepted(row, moved=True):
    """Did Gatekeeper accept the file?

    Without an attached ticket, Gatekeeper asks Apple's server. That server's web certificate ends on
    25 February 2027, so a Mac whose clock we moved past it cannot ask, and "Unnotarized" says nothing.
    """
    if moved and row['clock_before'] > '2027-02-25' and row['stapled'] == 'no' and 'Unnotarized' in row['spctl']:
        return None
    return {'accepted': True, 'rejected': False}.get(row['spctl'].split(' ')[0])


def as_listed(row):
    """Is the installer what installers.tsv says it is?"""
    if not row['kind'].startswith(('old', 'new')):
        return True
    stamped = row['kind'] == 'new' or row['kind'].startswith('old-stamped')
    return row['authority'] == row['kind'].split('-')[0] and (row['time_stamp'] != 'no') == stamped


def known_answers(rows, day, real=None):
    """The checks that must come out right before anything else counts."""
    def every(kind, test):
        some = [r for r in rows if r['kind'] == kind]
        return bool(some) and all(test(r) for r in some)

    clock = [r[k] for r in rows if r['clock_before'] != '-' for k in ('clock_before', 'clock_after')]
    return [
        (f'the clock showed {"the real date" if day == "today" else day} before and after every check',
         bool(clock) and all(c.startswith(dates(day, real)) for c in clock)),
        ('every installer was fetched, and its authority and time stamp are as listed',
         bool(rows) and all(r['clock_before'] != '-' and as_listed(r) for r in rows)),
        ('new authority: installs, and Gatekeeper accepts it',
         every('new', lambda r: installs(r) is True and accepted(r) is True)),
        ('not signed: Gatekeeper refuses it', every('unsigned', lambda r: accepted(r) is False)),
        ('not a package: does not install', every('not-a-package', lambda r: installs(r) is False)),
    ]


def finding(rows, day):
    """One plain sentence for each question."""
    def names(kind_start, value):
        return [r['name'] for r in rows if r['kind'].startswith(kind_start) and installs(r) is value]

    ended = [r for r in rows if r['kind'] == 'old-unstamped-ended']
    looks = any(installs(r) is False for r in ended)
    out = ['The installer command ' + ('refuses' if looks else 'does not refuse')
           + ' an installer whose certificate has ended and that has no time stamp.']
    for start, text in (('old-stamped', 'Old authority with a time stamp'), ('old-unstamped', 'Old authority without a time stamp')):
        out.append(f"{text}: {len(names(start, True))} installed, {len(names(start, False))} did not.")
    if day != 'today' and not looks:
        out.append('So for this route the end date changes nothing: it is not looked at.')
    return out


def report(rows, day, macos, real=None):
    """Returns the report as text, and whether the run counts."""
    known = known_answers(rows, day, real)
    good = all(ok for _, ok in known)
    out = [f'## macOS {macos}, clock: {day}, from the command line', '',
           '| Installer | Kind | Installs | Gatekeeper accepts it | Time stamp | Ticket attached |',
           '|---|---|---|---|---|---|']
    out += [f"| {r['name']} | {KIND.get(r['kind'], r['kind'])} | {WORD[installs(r)]} | {WORD[accepted(r, day != 'today')]} | {r['time_stamp']} | {r['stapled']} |"
            for r in rows]
    out += ['', '**Known answers**', '']
    out += [f"- {'right' if ok else 'WRONG'}: {text}" for text, ok in known]
    out += ['', '**Finding**', '']
    out += [f'- {line}' for line in finding(rows, day)] if good else ['- A known answer is wrong, so this run proves nothing.']
    out += ['', '**What the tools said**', '', '| Installer | Clock | pkgutil | spctl | installer |', '|---|---|---|---|---|']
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
