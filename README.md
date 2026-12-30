# SCDLDS Courses

One website for all courses offered by the Safexpress Centre for Data, Learning and Decision Sciences, Ashoka University.

Each course is a folder inside `courses/`. All courses share one design.

**To add or update a course, read [AGENTS.md](AGENTS.md).** It is written for people as well as AI assistants. `CLAUDE.md` points Claude Code to the same guide.

## Preview on your computer

With Ruby 4.0 or newer installed:

    bundle install
    bundle exec jekyll serve

Then open <http://localhost:4000>.

## Publishing

The website is hosted on Vercel, which rebuilds it whenever a change reaches the `main` branch. If a course has a mistake, the build fails and the previous version stays online. Once the final domain is confirmed, add it in Vercel and set `url` in `_config.yml`.
