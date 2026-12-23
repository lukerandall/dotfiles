---
name: one-pager
description: "One-pager, demo write-up, explainer for a demo or talk, write up a feature before building it: one HTML page that teaches a technical audience a mechanism in a system they already know, with its evals and every figure verified against its source. Also gives the same look and fact-checking to a decision record, design proposal, status report, postmortem or deck written as an HTML page."
---

Last changed: 16 December 2026.

A one-pager is one HTML page that a technical audience reads on a screen during or after a demo. It teaches one mechanism in a domain the audience already knows, says why the mechanism is good, shows why this system can do it, lists the evals that decide whether it worked, and gives real results. Work through the seven steps in order. For another type of document, such as a decision record or a status report, read "Other document types" first.

Four files sit beside this one:

- `skeleton.html` holds the page's styles and its eight sections with placeholder text. Copy it to start a page.
- `primitives.html` shows the drawing vocabulary on an invented example. Open it before you draw.
- `scripts/check.sh` checks a finished page and renders it.
- `scripts/collection.py` builds a contents page and the links between several one-pagers.

A one-pager is written in one of three modes, and all three use the same eight sections:

- **After the feature.** The mechanism exists, and the page gives its results. When the mechanism exists and its measure is new, the page is still "after the feature": the eval is marked "proposed" and its result reads "not yet run".
- **Before the feature.** The mechanism is planned. The page states the concept, the planned mechanism and the evals that will decide whether it worked, with baselines measured now and every result shown as "not yet run". The page is then the feature's success criteria, and it becomes the demo once the results exist.
- **Generic pattern.** The page teaches a process or a pattern that belongs to no single system, for readers in any organisation. The "Generic pattern" section below gives its rules.

A one-pager the owner has already accepted for the same project is the best reference. Look for one beside the project's records, and read it in full before step 3.

## Steps

1. **Point.** Agree the topic with the owner when the owner has not named it. Then write three sentences in your working notes: the mechanism in one sentence, the point of doing it in one sentence, and the property of this system that makes it possible. The point is a goal or a fact a reader can repeat, such as "every public function has a test that fails when its result changes". Then write the mode. The mode is "before the feature" when the change that builds the mechanism has not merged, and "after the feature" when it has. Work that is part merged takes "after the feature", and its unfinished evals read "not yet run". Done when each sentence stands without the other two and the mode is written.
2. **Facts.** Read the source records in full: the plan or design record, the status or progress record, the measuring tool's saved reports, and the merged change itself at its commit. Then write `sources.tsv` beside the page with one row per figure and per example: the value, what it counts, the source path or the command, the date, the commit, and how you checked it. Check each row one of these ways, in this order of preference:
   - Run the measuring tool the project's records name, and read the value off its output.
   - Recompute the value from the repository at the named commit, with `git show <commit>:<path>` and a count.
   - Read the value in the tool's saved report or the record, and confirm the commit it names exists. Prefer a value that two records state independently.

   When the local checkout is behind the main branch, run the main branch's measuring script from a scratch copy, and record the script's commit in the row. When the named tool fails, run the test or count underneath it directly, give the failure its own row, and say on the page that the tool failed. A timing taken on a machine under other load says so beside the figure. A test file run outside its workspace is recorded as "run standalone". For a figure from a locally patched build, save the patch beside the page, name it in the row, and say on the page that the shipped tool does not print the figure.

   A row with no commit says why: "repository does not exist yet", or "the owner's brief of <date>" for a fact the owner stated. Cite a record by its path inside its records repository, never by a path on your machine, because a local path can hold a name from another context.

   A behaviour you read in the code and did not run gets "read in the code, not run" in its row, and your reply names it. A figure taken from traces or samples says in its row which environments the samples come from, and the page calls it "production" only when every sample is from production. A figure whose only source is your own arithmetic over two records is an estimate: print it only when a record states it, or mark it "proposed".

   Find the evals that decide whether the work succeeded, and give each one a row. Look in this order:
   - The project's eval records. The owner's `evals` skill describes them and the command that lists the evals about a subject.
   - The project's test suites and their run records, including its review or audit suites.
   - The project's definition of done, plan, trial record or README, which name measures and targets.
   - The measuring tool's saved reports, and the result records that a change's status record cites.
   - A test or lint in the repository that fails when the mechanism regresses.

   For each eval write what it measures, the command or suite that runs it, the baseline, the target and who set it, and the latest result, each with its date and commit. When the work has no recorded eval, propose up to three: what to measure, how, and a baseline you measured now. Mark each one "proposed". Never write a result that no run produced.

   Before the page coins a term, search the project's records and the web for an existing meaning of it. Use the existing term when one fits, and define a new one where it first appears.

   Check each example against the real system: the name exists at the commit, and the behaviour the page describes is what the tool reports. Leave out every figure and example that has no checked row, and list what you left out in your reply. Done when every number and every named thing you plan to print has a row.
3. **Picture.** Choose the one structural picture that shows the mechanism at its most general level, and draw the form the audience knows from code beside the same structure in this system. A change to a document can be "one rewrite of a tree", drawn as an expression tree beside the document's tree. A latency fix can be "a chain of awaits", drawn as three lines of code beside the request's real waits. A simplification of the real implementation is fine when the caption says the drawing simplifies. A page that compares two mechanisms draws one panel for each over the same real object, and each caption names the side that mechanism holds fixed. Done when one sentence names the structure and both halves of the picture show it.
4. **Outline.** Fill the eight sections of `skeleton.html` as one line each before writing any of them:
   1. Purpose: the point as a pull quote, then three or four bullets. One bullet says what the result does not prove, and the last gives the headline figure with its date.
   2. The general concept as the step 3 picture. One bullet under the picture says what the mechanism does not cover, and a second may relate it to neighbouring mechanisms.
   3. Definitions in one compact block of at most four terms, then the one rule that ties the terms to this system.
   4. One interactive or worked example on the real system. Three forms work: a picker of real cases that plays each through a diagram, the real object at each commit of its history with the lines each change removed, and a real before-and-after pair. Show at most 25 rows of a real list, and say how many the list holds. When the example the owner named has nothing to highlight, pick a real object that does, and say in your reply that the example changed. An example on a version that has since been retired is allowed when you replayed it by hand: label it with the replay's date and commit.
   5. Why this system makes it possible: three properties of the system, each with the fact that shows it, and one bullet that says what the mechanism needs and a system without those properties lacks. Never name another system.
   6. Evals: at most three evals, each with what it measures, how it is run, its baseline, its target and its latest result. The Evals section below gives the rules.
   7. Results: at most four big numbers or one before-and-after table, one breakdown, and what moved the figure. Before the feature, the section is titled "Baseline" and holds only what was measured now.
   8. Next steps: three or four bullets, which name the open question and what is not measured.

   The footer gives the idea's origin in one line and one line that names the source of every figure with its date. The origin line names who set the idea out and when only where you can cite the publication. Otherwise it gives the pattern's usual name and two tools that apply it elsewhere. Check that the cited pattern describes what this system does, as well as that the publication exists: a real citation of a neighbouring mechanism misleads. The line holds at most two citations, and further prior art goes in `sources.tsv` rows marked "prior art". A page that may name no tool gives the pattern's usual name and two kinds of tool, such as "a linter's rule set and its inline exemptions".
5. **Write.** Fill the sections in the register below. Cut until the page meets the length budget.
6. **Build.** Copy `skeleton.html`, keep its styles, and follow the drawing style, the design standard and the page rules below.
7. **Check and save.** When another writer may have changed this skill since you started, read `SKILL.md` and the header of `scripts/check.sh` again first, and copy the current styles of `skeleton.html` into the page. Run `scripts/check.sh <page> <folder>` with `CLICK` set to one selector for each control group, so one state other than the first is rendered too. Fix every FAIL and read every WARN line. The script renders the page again in tiles of 1,400px, because a long page is unreadable as one image: read the tiles of the 1280px light page, the 360px dark page, the 700px light page and the clicked page, and find each clicked control in a tile. Then read every number on the page back against `sources.tsv`. Set `NAMES` to the names the page must not hold, as the Privacy section says. Save the page as `index.html` in a folder named `one-pager-<slug>` beside the topic's records, in the project's board or records folder. Publish nothing and commit nothing unless the owner asked for it.

## Evals

The Evals section is on every one-pager by default. It lists the evals that decide whether the work succeeded, so a reader can run them and a later page can be compared with this one.

- Each eval is one block: a name that says what is measured, the command or suite that runs it in `code`, one sentence on what passes, and three cells for baseline, target and latest. Each cell gives the value, its date and its commit.
- The large value in a cell is one number, one ratio or at most three short words, such as "88%", "2 of 5" or "not yet run". Its qualifier, date and commit go on the small line under it, because a long value wraps to five lines in a narrow cell.
- Each eval carries one status word: "met", "not met", "open" (the figure moved and the target is not reached), "not yet run" or "proposed".
- A target comes from a record: the definition of done, a decision or the owner's words, with the date. A target you chose is marked "proposed".
- A result that does not exist reads "not yet run", with what has to happen before it can run. The cell stays on the page. When the baseline is the only measurement, the baseline cell holds it and the latest cell reads "not yet run".
- An eval made of several counts reads as "2 of 5 at zero", with the counts in `sources.tsv`.
- A result measured on a build host or a stand-in says so in its cell or in the bullet beside it. Keep it apart from a production figure, and give the production eval its own block even when it is "not yet run".
- A baseline that spans several repositories has no single commit. Its cell points at the grid or the footer line that names each repository's commit.
- When the records hold more than three evals, print the three that decide the outcome and name the record that lists the rest.
- When a rounded figure sits within one rounding step of its target, print the unrounded value beside it: "80.0% (79.96%)" against a target of 80%.
- Section 7 may repeat an eval's headline figure as a big number. Every other figure stays in one place.

An illustrative block, with invented values: "Images stored at the right width. `make check-widths`. Baseline 61%, 2 March, a1b2c3d. Target 100%, the plan of 1 March. Latest 88%, 9 March, d4e5f6a. Open."

## Before the feature, and the update afterwards

A one-pager written before the feature exists follows every rule here, with these differences:

- The header carries the `.mode` line from the skeleton: "Written before the feature. Results: not yet run."
- Sections 2 to 5 describe the planned mechanism in the present tense. The purpose section says once that it is planned and names the design record.
- The worked example in section 4 uses the real inputs the mechanism will take, as they are at a named commit. When the mechanism must reproduce something that exists today, show that real output and say the mechanism has to reproduce it.
- Section 7 is titled "Baseline, <date>".
- A measure no record defines, such as a line count you took now, is a proposed eval with a proposed target.
- The page may show a file or a record that the feature will add. Its caption starts with "Proposed", and its row in `sources.tsv` reads "proposed by the page".

To update the page once the feature has merged:

1. Run each eval's command again at the merge commit, and write the result, date and commit into its latest cell and into `sources.tsv`. Keep every baseline and target as written. When a target changed, print the new target and say who changed it and when.
2. Check sections 2 to 5 against what was built, and change each sentence that the build made untrue. Run the worked example on the real system and correct what it shows.
3. Remove the `.mode` line, retitle section 7 "Results, <date>", fill it, and rewrite the last purpose bullet with the headline figure.
4. Rewrite the next steps, then run step 7 again.

## Generic pattern

A one-pager about a process or a pattern that belongs to no single system follows every rule here, with these differences:

- The header carries the `.mode` line: "Describes a pattern. Results: none measured here."
- The page names no organisation, product, repository or tool. Every name in a drawing or a code block is a placeholder, and the caption or the lead calls it illustrative. The fidelity rule still holds for structure: draw the shape a real system has, with the names replaced.
- Study at least two real systems that use the pattern before drawing it, and take the richer structure. `sources.tsv` records what you studied as "a mapping file in a private repository", with the date, and names none of it.
- The Evals section lists the measures the pattern is designed to produce, each marked "proposed" or "not yet run". Print a real aggregate only when the owner agreed that it may leave its context, and print it without a name.
- Section 7 is titled "Output of one run" and shows the shape of a result with placeholder values, labelled illustrative.
- Section 5 says what an organisation needs for the pattern to work, in place of the properties of one system.

## Collections

A collection is a folder of one-pagers that are published together: a contents page and one folder per page.

1. Write `collection.tsv` as the header of `scripts/collection.py` describes: the collection's title, one line on what a one-pager is, and one line per page with its group, slug, source path, date, title, summary and an optional note such as "detailed technical note".
2. Run `scripts/collection.py collection.tsv <folder>`. It copies each page to `<folder>/<slug>/index.html`, adds an "All one-pagers" link at the top of each copy and previous and next links at its foot, writes `<folder>/index.html`, and fails when a link between them does not resolve. A page whose source does not exist yet is listed as pending.
3. Run `CONTENTS=1 scripts/check.sh <folder>/index.html`, and run `scripts/check.sh` on every copy.

- Each page keeps its own copy beside its topic's records. That copy is the source, so edit it and run the script again. Never edit a copy in the collection.
- Each copy stays one self-contained file, so a reader can be sent one page without the rest.
- A collection sits in one context, and the Privacy section applies to it as a whole. A generic-pattern page may sit in any collection. Set `NAMES` when you check each copy.
- Group the contents by subject in at most four groups, and write each summary as one sentence that states the page's point.
- An older page that predates a rule, such as one with no Evals section, goes in as it is. Report the check it fails in your reply.

## Other document types

The skill has two layers, and another type of document keeps the first and changes the second.

- **The look** applies to every document type: the styles in `skeleton.html`, the marks in `primitives.html`, the Drawing style, Design standard, Page rules, Register and Privacy sections, and the fact-checking of step 2 and step 7 (`sources.tsv`, checked figures, `scripts/check.sh`).
- **The form** belongs to the one-pager: the eight sections of step 4, the length budget and the Evals section.

The request may change the form. It may name the audience, the length, sections to add or drop, or a different type such as a decision record, a design proposal, a status report, a postmortem or a deck. Apply what the request says, keep the look, and do steps 1, 2 and 7 in full. Where the request is silent, keep the one-pager's rule.

1. Look for `forms/<type>.md` beside this file. When it exists, follow it in place of step 4, the Length budget and the Evals section.
2. When no form exists, write one line per section in your working notes before writing: the reader's question, then the sections that answer it in the order the reader needs them. Tell the owner the sections and the length you chose in your reply.
3. Pass the form's limits to the check: `scripts/check.sh --words <n> --sections <n> <page>`, with `--no-evals` when the form has no Evals section.
4. When the owner has asked for the same type twice and accepted a page, save its form as `forms/<type>.md` from that page. A form file gives the reader's question, the sections with one line on each, the length budget, whether evals apply, and the `check.sh` options. Create no form file before the second request.

A short one-pager is the first form to reach for when the audience has five minutes or the topic is one rule or one decision. It has six sections: purpose, concept, example, evals, results and next steps. Define each term where the concept section first uses it, and put the system's properties in the example's bullets. Check it with `scripts/check.sh --sections 6 --words 1100 <page>`.

A deck is one HTML page whose sections are slides. Add `section{min-height:100vh}` to the page's styles, give each section one claim and one picture, and apply the word budget to the whole deck.

## Length budget

The audience's attention lasts about half of what a thorough page holds, so write the thorough outline and then cut it to half.

- Eight sections, each readable in about 10 seconds apart from its picture.
- No paragraph of prose. A section holds a heading, an optional lead of at most two sentences, and bullets, a pull quote, a code snippet, a table or a diagram.
- At most four bullets in a list, and at most two sentences in a bullet.
- At most two pull quotes on the page.
- `check.sh` counts the visible words. It leaves out `pre` and `code` text, so real names and snippets cost nothing, and it leaves out elements that start hidden, so the other states of a control cost nothing. The budget is 1,450 by its count, and a good page has 1,050 to 1,350. When the owner allowed a page to run long, pass the agreed limit as `--words <n>` and say so in your reply.
- `check.sh` also lists each list of more than four bullets, each lead of more than two sentences, and each heading that starts with Why, How, What or Where, so you can check it against the title rule.

## Register

Write for engineers in a technical talk. State each fact once, in a plain declarative sentence that names its subject.

- Title the page with a noun phrase that names its subject, such as "Mutation testing for image pipelines" or "Request latency in the upload service". A title makes no claim, and it has no slogan, no teaser and no pair of imperatives after a colon. Section headings follow the same rule, except that the concept section's heading may state the concept in one plain sentence.
- Use the system's own terms and real names: the function, the file, the command, the record.
- Give a number wherever a word such as "fast", "many" or "most" would go, with its unit and what it counts.
- State a comparison with an older design as a property a design needs. Write "when the branches are written as program code, a tool cannot list one document's decision points". Name no other system and no product.
- Say what the result does not prove, in the purpose section.
- Label every simplification and every estimate as one.

These constructions are banned, and `check.sh` lists the lines that hold them:

- Juxtaposition as a device: "not X but Y", "X, not Y", "instead of", "rather than". State Y.
- Rhetorical questions, slogans and exclamations.
- Hype words and praise of the work: "powerful", "seamless", "robust", "simply", "unlock", "magic".
- Phrases that announce content: "the key insight", "at its core", "in other words", "it turns out".
- Metaphor for an ordinary technical thing.
- A closing line that sums up a section. End each section on its last fact.

## Drawing style

A drawing on a one-pager is a stylised technical representation: the real structure with real names, drawn with a small vocabulary, with everything the point does not need left out. `primitives.html` shows each mark. Copy its markup, and replace every label.

- **Real structure, drawn stylised.** A tree panel keeps the tree's real shape and shows real node names, real types and real values. One muted row, such as "the document's other nodes", stands for everything that does not carry the point, and the caption says "the drawing simplifies the stored document".
- **Fidelity.** Every label in a drawing is a real name or value from the system, or a plainly marked placeholder. The abstraction removes detail and never invents it.
- **Code beside its structural form.** Put the idea in code the reader knows on the left and the same structure in this system on the right, so the reader sees that the two are one idea. On a narrow screen the pair stacks. The pair gives the code a narrow column, and `.trees.even` gives both halves the same width when the code is wide.
- **One accent for the change.** The accent colour marks only the thing being explained: the rewritten leaf, the moved bar, the removed line, the headline figure. The old value stays beside the new one, struck through. Everything else is neutral ink and greys. Green and red appear only on a verdict word.
- **A small vocabulary of marks.**
  - A bordered monospace chip is a value or a name. A filled chip with no border is a reference to another node. A grey word in front of a chip is the field's name.
  - A rounded box is a node. A pill is a message or a start. A heavier border marks an ending.
  - A connector is a thin line with a small arrowhead. Thin lines join a tree's rows.
  - A label sits on its mark: on the edge, in the box, at the end of the bar. Draw no legend.
  - One stroke family: 1.5 for boxes, 1.75 for edges, and 2.75 to 3.5 for the active path.
  - A node whose label is a long real id does not fit beside another node. Stack such nodes in one column and route the edges along rails at the sides, or draw the structure as the HTML tree.
  - Spacing is generous: at least 32px between a tree's rows and 40px between a diagram's nodes.
- **Bars are HTML.** Draw a bar, a waterfall or a grid of cells as HTML elements with percentage widths, and print each value as text beside its bar. A stacked bar uses the `.hbar` row: ink for what held, the accent for the segment that moved, and the old value struck through beside the new one. Keep SVG for node diagrams, where text is 19 units in a drawing 420 units wide, so it stays readable at 320px.
- **A record card and a timeline.** The `.entry` card shows one record with its fields as chips. The `.tl` timeline shows one row per subject against a decision line, with each value as text at the end of the row.
- **A grid of subjects by rules.** The `.rgrid` rows show a status for each subject under each rule: one status word, one line that says why, and the place in the code. Green and red mark only the status word.
- **Interaction only where it shows the mechanism.** Three forms are enough: buttons that rewrite the drawing in place, with one sentence that says what the selected rewrite does; a path that plays through a diagram; and a verdict as one word and one line that says why. Each state shows real behaviour. When one of the changes has no place in the picture, say so in one sentence beside the controls, such as "the fourth change acts once at start, so the timeline has no button for it".
- **No dense small print.** A chart of thousands of dots and a cramped diagram are hard on the eyes, however much data they hold. An infographic of how the mechanism works does more than a chart of the totals.

## Design standard

The page looks polished, and every visual element carries information.

- Generous type: 18px body, 1.55 line height, and no text under 14px.
- Draw a chart only when it answers a question the reader has, and give each bar its value as text.
- Remove a mark that means nothing: no gradient, no icon without meaning, no shadow apart from a floating verdict panel, no emoji.
- The first state of every control is written in the HTML, and the script only toggles classes and text, so the page is complete with scripts off.

## Page rules

- One self-contained HTML file: its styles and script are inline, and it loads no image, script or data from a URL. The one external request is the font stylesheet in the skeleton, which is fetched from Google's font servers, and those servers see each reader's IP address. Each font stack falls back to system fonts, so removing the three font links in the head is safe for a page whose readers should not be seen by a third party.
- Light and dark themes come from `light-dark()` custom properties with plain fallbacks, and `:root[data-theme=light]` and `:root[data-theme=dark]` override the system setting.
- The layout works from 360px to wide screens with no sideways scroll. A `pre` scrolls inside its own box.
- SVG text takes an explicit `fill` from a custom property.
- Controls are `button` elements with `aria-pressed`, at least 44px tall, with a visible focus ring. A link inside a sentence keeps the height of its line. A live region announces the result.
- The script is the last element of `body`, wrapped in `{ }` with a `try` inside, and reads every element it needs by id.
- `prefers-reduced-motion` removes every transition and animation.

## Privacy

A one-pager for one context never names another context's projects, repositories or tools. A page about an employer's or a client's work names none of the owner's personal projects, and a page about a personal project names no employer or client and none of their systems. When a fact depends on a name from another context, describe the thing generically or leave the fact out, and say in your reply what you left out. Before saving, run `scripts/check.sh` with `NAMES` set to the names from the other context, separated by commas. The script fails when the page or the `sources.tsv` beside it holds one of them.

A finished page stays with the project's records. Copy no page, figure or system name from any project into this skill's files.

## Done when

- `sources.tsv` has a checked row for every number and every example on the page, and each row names a date and a commit.
- The page has the eight sections and the two footer lines, and its Evals section gives a baseline, a target and a latest result or "not yet run" for each eval.
- Every label in every drawing is a real name or value, and each caption names what the drawing leaves out.
- `scripts/check.sh` prints no FAIL, and you have read each WARN line and the tiles of three renders.
- A page in a collection was copied there by `scripts/collection.py`, and the script reported no broken link.
- Your reply names the page's path, the mode, the figures you could not verify and left out, and that nothing was published.
