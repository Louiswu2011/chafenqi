# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

## Claude 工作流程

- 主会话（Opus）负责调研、写计划、拆分任务、登记 PROGRESS.md，以及最终审查和合并。
- 每个子任务交给 `implementer` subagent（Sonnet，定义在工作区根目录的 `.claude/agents/implementer.md`；需要它时从工作区根目录启动会话），由它按计划在对应 worktree 中修改、构建、验收。
- subagent 同一任务连续失败 3 次后停止，返回失败报告，由 Opus 接手。
- worktree 用 AGENTS.md 规定的 `.worktrees/` 路径（git 命令），不要用 `.claude/worktrees/`，以便其他 agent 能看到。
