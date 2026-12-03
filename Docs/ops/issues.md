# Issues

Issues record what host developers and Diverge need from the SDK and why. What shipped is in
`CHANGELOG.md` and the GitHub releases.

## Opening an issue

Open issues from their form on GitHub: **New issue**, then **Bug report**, **Feature request**
or **Task**. The form sets the issue type and asks for each section. Blank issues are off.

This repository is public. Never paste access tokens, API keys, conversation content or your
users' personal data. Report a security problem privately through
**Security → Report a vulnerability**, which the issue chooser links to.

Diverge members can also open an issue from the command line, using the headings the form
writes, `### <field>` followed by the answer. GitHub keeps `--type` only from accounts with
write access; for anyone else, Diverge sets the type at triage.

```bash
gh issue create --type Bug --title "Chat opens blank after a cold start" --body-file issue.md
```

## What every issue has

| Part     | Rule                                                                                                          |
| -------- | ------------------------------------------------------------------------------------------------------------- |
| Type     | Bug, Feature or Task: the organization's issue type, set by the form                                          |
| Title    | A plain description of 10 to 100 characters, first word capitalised: no `[Bug]` tags, priorities or "urgent"  |
| Sections | The sections its type's form requires, answered                                                               |
| Area     | At least one `area:` label, from the form's Area field                                                        |
| Priority | The **Priority** issue field, set at triage; until then the issue has `needs-triage`                          |

Required sections by type:

| Type    | Required                                                                                   |
| ------- | ------------------------------------------------------------------------------------------ |
| Bug     | What happened, What should have happened, SDK version, iOS version and device, Impact, Area |
| Feature | The need, Urgency, Area                                                                    |
| Task    | The work, Area                                                                             |

## The Issue check

The **Issue check** workflow (`.github/workflows/issue-check.yml`) runs on every change to an
open issue. While the issue has no area label, it adds the ones the form's Area answer names;
after that, triage owns the areas. It adds `needs-triage` while the Priority field is empty and
removes it once it is set, and keeps one comment listing what the issue is missing. Editing the
issue checks it again, and the comment disappears once nothing is missing. GitHub cannot refuse
an issue, so nothing is closed for breaking the format.

Setting an issue field sends GitHub no issue event, so the workflow also runs every hour over
the open `needs-triage` issues; the label can stay up to an hour after triage.

If `needs-triage` stays on issues that have a Priority, or comes back after someone removes it,
the workflow's token cannot read the Priority field. Disable the **Issue check** workflow
(**Actions → Issue check → Disable workflow**) until the field's visibility is sorted out; the
forms and labels keep working without it.

The rules live in `Tools/IssueCheck`, a Swift package of its own: `IssueContract` holds them as
pure functions and `issue-check` applies them through `gh api`. Its tests also keep the forms'
required fields and Area options in step with the contract, and run on every pull request that
touches the tool or the forms:

```bash
make issue-tools-test
```

To see what the check would do to an issue, run it without `--apply`; it prints the label
changes and problems and changes nothing. `--apply` is for the workflow: run by hand, it comments
from your own account, and the check only ever updates or removes comments its bot wrote.

```bash
swift run --package-path Tools/IssueCheck issue-check check 12
```

## Priority

Priority is the organization's **Priority** issue field (under **Fields** on the issue), not a
label. It is visible only to organization members and the repository's collaborators.

| Priority | Meaning                                                       |
| -------- | ------------------------------------------------------------- |
| Urgent   | Drop everything: a host release or a critical flow is blocked |
| High     | Next up                                                       |
| Medium   | Normal                                                        |
| Low      | When time allows                                              |

## Labels

| Label                  | Meaning                                                     |
| ---------------------- | ----------------------------------------------------------- |
| `area: ui`             | The chat screen, theming, localisation and accessibility    |
| `area: engine`         | Conversation state, wire models and SSE parsing             |
| `area: networking`     | Requests, the host's token and the streaming transport      |
| `area: sample`         | The Sample app host developers copy from                    |
| `area: docs`           | README, DocC and the integration guides                     |
| `area: infrastructure` | CI, releases and repository tooling                         |
| `needs-triage`         | Waiting for Diverge to set a priority                       |

The type replaces `bug` and `enhancement` labels. To add or change an area, change
`IssueContract.areas` and the three forms' Area options (the tests fail until both match), then
apply the labels; the command prints the changes first and never deletes a label:

```bash
make issue-labels
swift run --package-path Tools/IssueCheck issue-check labels --apply
```

## Triage

Diverge triages the `needs-triage` issues: it sets the Priority field from the reporter's Impact
or Urgency answer, sets the type if the issue has none, and corrects the area labels. To reject
an issue, close it as not planned or as a duplicate.

When you change an issue's area, add the new label before removing the old one. An issue left
with no area label gets the areas from its form's answer again.
