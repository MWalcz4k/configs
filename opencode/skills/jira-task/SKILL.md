---
name: jira-task
description: >
  Create Jira tasks/tickets and put them on the team's board. Load when asked
  to create a Jira task, file a ticket, open a Jira issue, or write up a task
  for Jira. Triggers: "create a jira task", "file a ticket", "open a jira
  issue", "raise a task", "create a ticket for this", "put it in the sprint".
license: MIT
compatibility: opencode
---

# Jira Task Creation

Use this skill to create Jira issues via the Jira MCP tools.

## Defaults

Read [boards.local.md](boards.local.md) next to this file first: it has the
Jira site, the teams I work in, and their projects and boards. If it doesn't
exist, ask me for the site and project.

- **Team / board**: if I work in more than one team, **ask which one** before
  creating a task, unless I already said it. Don't guess from the topic.
- **Always put the task on the board** unless I ask otherwise (e.g. "backlog
  only"): on a Scrum board that means the active sprint, on a Kanban board
  creating it in the project is enough. If the sprint assignment fails, the
  response still has the issue key: report it and retry the sprint move alone,
  never create the issue twice.
- **Assignee**: me, unless I say otherwise.
- **Issue type**: `Task`, unless I explicitly ask for something else (e.g. Bug, Story).

### "Create a ticket for this"

When I ask at the end of a session, usually with "and move it to done":

- "This" is the main work of the whole thread, not the last thing we touched.
  If the thread covered several unrelated things, name the one you picked.
- Write the four sections from what was actually done. Don't interview me.
- Link the MRs in the task, and put the key in each open MR's Task section,
  without asking.
- Move it to the status I asked for, and mention any MR that isn't merged yet.

## Required content

Every task description has exactly these four sections, **each rendered as
its own Jira "info" panel**, in this order:

1. **Description** — what the task is about, the problem or goal.
2. **Acceptance Criteria** — a checklist / bullet list of conditions that
   must be true for the task to be considered done.
3. **Technical Solution / Design** — how it will be implemented, notable
   technical decisions, affected components.
4. **Notes** — anything else: risks, open questions, links, caveats.

Ask only for what's missing and can't be derived from the request, the thread or
the code. Never invent content. It's fine for a section to be short (e.g. "N/A" for
Notes), but don't fabricate acceptance criteria or technical detail.

## Building the ADF description

Jira issue descriptions support info panels only via **ADF** (Atlassian
Document Format), not plain markdown. Use `contentFormat: "adf"` on
`jira_createJiraIssue` and pass the `description` as a stringified ADF `doc`.

Each section is a heading followed by an `info` panel:

```json
{
  "type": "doc",
  "version": 1,
  "content": [
    { "type": "heading", "attrs": { "level": 3 }, "content": [{ "type": "text", "text": "Description" }] },
    {
      "type": "panel",
      "attrs": { "panelType": "info" },
      "content": [
        {
          "type": "bulletList",
          "content": [
            { "type": "listItem", "content": [{ "type": "paragraph", "content": [{ "type": "text", "text": "<description point 1>" }] }] },
            { "type": "listItem", "content": [{ "type": "paragraph", "content": [{ "type": "text", "text": "<description point 2>" }] }] }
          ]
        }
      ]
    },
    { "type": "heading", "attrs": { "level": 3 }, "content": [{ "type": "text", "text": "Acceptance Criteria" }] },
    {
      "type": "panel",
      "attrs": { "panelType": "info" },
      "content": [
        {
          "type": "bulletList",
          "content": [
            { "type": "listItem", "content": [{ "type": "paragraph", "content": [{ "type": "text", "text": "<criterion 1>" }] }] },
            { "type": "listItem", "content": [{ "type": "paragraph", "content": [{ "type": "text", "text": "<criterion 2>" }] }] }
          ]
        }
      ]
    },
    { "type": "heading", "attrs": { "level": 3 }, "content": [{ "type": "text", "text": "Technical Solution / Design" }] },
    {
      "type": "panel",
      "attrs": { "panelType": "info" },
      "content": [
        { "type": "paragraph", "content": [{ "type": "text", "text": "<technical solution text>" }] }
      ]
    },
    { "type": "heading", "attrs": { "level": 3 }, "content": [{ "type": "text", "text": "Notes" }] },
    {
      "type": "panel",
      "attrs": { "panelType": "info" },
      "content": [
        { "type": "paragraph", "content": [{ "type": "text", "text": "<notes text>" }] }
      ]
    }
  ]
}
```

Notes on ADF construction:

- Use `bulletList` for Description and Acceptance Criteria — both should
  default to bullets over prose paragraphs.
- Multiple paragraphs within one panel are allowed — just add more
  `paragraph` nodes to that panel's `content` array.
- Every `panel` must have `attrs.panelType: "info"`.
- Don't wrap the whole doc in an outer panel — one panel per section only.

## Workflow

1. Settle the team (see Defaults).
2. Gather the summary (issue title) and the four section contents from the
   request and the thread. Ask only about what's missing and can't be derived.
3. Build the description. Use the ADF `doc` above if the create tool accepts
   `contentFormat: "adf"`. If it only takes markdown/html, send HTML with
   `contentFormat: "html"`: an `<h3>` per section, each body wrapped in
   `<div data-type="panel-info">…</div>`.
4. Call the create tool with the site, project key, issue type, summary,
   description and `contentFormat`, assignee, and the active sprint if the board
   has sprints.
5. Report back the issue key, a link (`https://<site>/browse/<KEY>`), and the
   sprint/board it landed on.

## Style

- Description: keep it short — prefer a bulleted list over prose paragraphs.
  Only fall back to 1-2 short sentences if the content genuinely doesn't
  break into bullets.
- Acceptance Criteria: bullet points, testable/verifiable statements, not
  vague ("Users can filter by date" not "Filtering works well").
- Technical Solution / Design: can include bullet points if there are
  multiple discrete decisions; otherwise prose.
- Notes: short, only include what's relevant — write "N/A" if there's
  nothing to add.
