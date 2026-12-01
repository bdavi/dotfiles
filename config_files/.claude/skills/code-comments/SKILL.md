---
name: code-comments
description: Write code comments and docstrings that a reader arriving cold can trust, and review the comments in a change - deciding for each one whether to keep, cut or rewrite it, with the rewrite. Use when writing or editing comments, docstrings or module docs, before finishing any change that adds them, and when reviewing a pull request or branch whose diff adds or edits comments. Defect-hunting in the code itself is review-rubric; this skill covers the comments.
---

# Code comments

A comment is read by someone who was not in the conversation that produced the code. They arrived at this one function from a search, a stack trace or a diff, and they will believe what the comment says, often more than they believe the code. A comment that is false, stale or in the wrong place costs them more than no comment.

The same checks serve both modes. Writing applies them before the comment exists; reviewing applies them to someone else's.

## Before writing: look at the neighbours

Open two or three files around the one you are changing and see how much they comment, and where: module docs only, every public function, inline notes on tricky steps, nothing on config. Match that. A change that comments far more densely than its surroundings reads as noise to the team that owns the code, however good each comment is, and reviewers will ask for it to be cut.

When the project's density is lower than you would like, put the extra explanation in the pull request description or the commit message, where it is read once at review time, not in the source, where it must be kept true forever.

## When a comment earns its place

Write one when the reader cannot get the information from the code beside it:

- **Why, not what.** The reason a step is done this way, especially when the obvious way is wrong.
- **A constraint from outside the code.** A limit set by another system, such as a proxy's request timeout, a vendor's rate limit or a field length in a partner's API, that the code has to respect but cannot show.
- **A trap.** Something that looks removable, reorderable or simplifiable and is not, with what breaks if it is changed.
- **Behaviour of another system** that the code relies on. Check it against that system's source or documentation before writing it down.
- **What a test protects.** A test comment says which mistake in the code the test would catch.

Anything else needs a reason to exist. Run the delete test on every sentence: would the reader do anything differently if it were gone?

## Where it goes

Put each comment where the person who needs it will be reading.

- **A function's doc is for its callers:** what it does, what it guarantees, its side effects, its results. Not how the body works.
- **Why one step works the way it does goes beside that step,** where whoever changes the step will read it.
- **A module doc is for the module's users:** what the module is for and the rules for using it.
- **Config and environment entries carry no usage notes.** Don't list who reads a value or what it is for beside its definition. That is written down once, in the module that reads it, and a second copy in the config goes stale without anyone noticing.

**Say each thing once.** When the same explanation would fit in two places, put it in the one that owns the behaviour and leave the other without it. Don't repeat in a doc what the signature, the function's name or a nearby list of return values already says.

## What never goes in

- **Narration of the body.** "First we load the user, then we check..." The code says that.
- **History.** What was tried, what it used to do, what changed during review, what came up in conversation. That belongs in the commit message.
- **What the code does not do,** recorded because someone asked about it. If it matters, it is a test.
- **Numbers copied from constants.** Prose that works through a timeout budget or a size limit drifts the first time a constant changes, and nothing fails when it does. State the constraint the numbers must meet ("the three calls together must finish inside the proxy's 60 second limit") and let the code hold the numbers. Where the constraint matters enough, check it in code: sum the constants and assert at compile time or in a test.
- **Lists of callers or consumers.** They go stale with every new caller. A search finds the callers when someone needs them.
- **Emoji or document emphasis markers.** Comments are plain prose. Where something needs weight, say why it matters in words.

## Writing it

- **Name things concretely.** The system, the value, the call: "the payment gateway's retry header", not "the header"; "the nightly export job", not "the job". A short term coined in a module doc does not reach the reader who landed on one function, so don't rely on one.
- **Full sentences for the why.** Compressed notes make the reader reconstruct what you meant.
- 🔴 **Every claim in a comment is a claim about the code, so check it like code.** "Only X can raise here", "this is never nil", "the caller has already validated this", "this never returns 409": each is an invariant, and readers act on it without checking. Before writing one, confirm it by reading every path that reaches the line. If you cannot confirm it, don't write it as fact. A false invariant in a comment is worse than none, because it stops the next person from looking.
- **A comment that says something cannot happen is a question about the code.** If a branch handles a case the comment says is impossible, either the case is possible and the comment is wrong, or the branch is dead and should go. A comment explaining dead code makes it look deliberate.

## Before finishing

Reread every comment you added or changed, and ask each one:

1. **Is it true?** Check every claim against the code as it stands now, including after any later edit in the same change.
2. **Is it needed?** Which sentences could the reader get from the code beside it? Delete those.
3. **Is it in the right place?** Doc for callers, inline for whoever changes the step, nothing on config.
4. **Is it said anywhere else?** Keep the copy at the owner and delete the others.
5. **Would a reader arriving cold understand it?** If someone said they didn't, what would you change? Change it now.
6. **What would make it false later?** A new caller, a changed constant or another error type can each falsify a comment without anything failing. If one would, rewrite the comment so it doesn't depend on that, or move the fact into code that fails when it changes.

Then compare the total against the neighbours once more.

## Reviewing comments

Put each comment the change adds or edits through the six questions above. Comments the change does not touch are out of scope, unless the change makes one of them false; that one is in scope.

Give each comment that fails a question one verdict:

- **cut** - it says nothing the reader needs, or says it in a second place. Name the place that already says it.
- **rewrite** - it is needed but unclear, misplaced or likely to go stale. Give the full replacement text, ready to paste, and where it goes if it moves.
- **wrong** - it states something the code does not do. Quote the claim and show the path that contradicts it.

Comments that pass get no entry. Don't praise good ones.

**Severity,** in `review-rubric`'s terms:

- A **wrong** comment is a `correctness` finding, `should_fix` at least, because the next developer will act on it. It is `blocking` when the false claim is what makes the code look safe: a comment hiding a real bug is the bug's camouflage, and the finding is about both.
- A comment that explains a dead branch is a `correctness` finding about the branch, with the comment as evidence.
- **cut** and **rewrite** are `nit`, unless the change's comment density is far out of line with the surrounding code. That is one `design` finding for the whole change, not one per comment.

When the reviewer's tool already has an output format, such as a guided review, use it. Otherwise, list the findings in file order, one entry each: the location, the verdict, a quote of the comment, and the reason in a sentence or two. Then give the rewrite or the contradicting path. Collect density into a single line at the end.
