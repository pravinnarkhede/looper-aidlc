---
description: 'Generate a step-by-step implementation task list from requirements (Copilot adaptation of /generate-tasks)'
mode: 'agent'
---

Requirements/description: `${input:taskInput:Feature request, task description, or a path to existing documentation}`

## Process

1. Analyze the functional requirements, user needs, and implementation scope from the input.
2. **Phase 1 — Parent tasks only**: create `tasks/tasks-{feature-name}.md` and generate the high-level parent tasks (roughly 5, use judgment). Always include `0.0 Create feature branch` as the first task unless the user says not to create a branch. Present just the parent tasks and ask: "Ready to generate the sub-tasks? Respond with 'Go' to proceed."
3. **Wait** for the user to say "Go" before continuing.
4. **Phase 2 — Sub-tasks**: break each parent task into actionable sub-tasks.
5. **Relevant Files**: list files likely to be created/modified, including test files, under a `## Relevant Files` section.
6. Save the final Markdown to `tasks/tasks-{feature-name}.md` using this structure:

```markdown
## Relevant Files

- `path/to/file1.ts` - why it's relevant
- `path/to/file1.test.ts` - unit tests for file1.ts

### Notes

- Unit tests should be placed alongside the code they test.
- Use `npx jest [optional/path]` to run tests.

## Tasks

- [ ] 0.0 Create feature branch
  - [ ] 0.1 Create and checkout a new branch (e.g., `git checkout -b feature/[feature-name]`)
- [ ] 1.0 Parent Task Title
  - [ ] 1.1 Sub-task description
- [ ] 2.0 Parent Task Title
  - [ ] 2.1 Sub-task description
```

7. As tasks are completed, check them off (`- [ ]` → `- [x]`) after each sub-task, not just after the whole parent task.

Assume the reader is a junior developer — be explicit and unambiguous.
