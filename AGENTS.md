# How to maintain the SCDLDS course websites

This guide is for everyone: teaching assistants, centre staff and AI assistants. You don't need web development experience. Everything here can be done by editing plain files, either in the browser on GitHub or on your computer.

## The one rule

**Edit only what is inside `courses/`.** Everything else is the shared design.

All courses use the same design, so there is nothing to style or copy. Changing a course's content never affects the design or another course. Changing the design updates every course, past and present.

## Where things are

```
courses/
  monsoon-2027/                  the semester
    machine-learning/            one course
      course.yml                 title, code, time, location, image
      index.md                   overview and prerequisites
      staff.yml                  teaching team and office hours
      schedule.csv               one row per lecture
      grading.md                 grading policy
      resources.md               textbooks and links
      materials/                 slides, notes, PDFs and photos
_starter-course/                 a blank course to copy
external-courses.csv             links to older course websites hosted elsewhere
```

Only `course.yml` is required. **If you delete any other file, its section disappears from the page.** Don't add other files or rename these.

The folder names become the web address: `courses/monsoon-2027/machine-learning/` appears at `/monsoon-2027/machine-learning/`. Don't rename a course folder once people have its link.

## Add a new course

1. Copy the `_starter-course` folder into the right semester folder, creating the semester folder if needed.
   - Semester folders: `spring-2028`, `summer-2028`, `monsoon-2028` or `winter-2028`.
   - Course folders: lowercase letters, numbers and hyphens, like `machine-learning`.
2. Replace the sample text in each file and delete the files you don't need.
3. Save (commit) your changes. The homepage lists the course automatically.

GitHub's website can't copy a folder, so do one of these:

- **On your computer:** copy the folder with GitHub Desktop or git, then commit and push.
- **In the browser:** choose *Add file > Create new file* and type the whole path, such as `courses/spring-2028/machine-learning/course.yml`. GitHub creates the folders. Paste in the text from `_starter-course/course.yml`, then repeat for each file you need.
- **With an AI assistant:** "Create a new course called Machine Learning for Spring 2028."

To repeat a course, copy last time's folder into the new semester instead, then update the dates, staff and links. Leave the old folder where it is, and **keep the same course folder name**: the pages for each semester then link to each other automatically.

## Add a lecture

1. Upload the slides to the course's `materials/` folder.
2. Add a row to `schedule.csv`:

```
lecture,date,topic,slides,notes,recording,reading
5,2027-09-08,Markov decision processes,05-mdp.pdf,,https://example.com/video,
```

| Column | What to write |
|---|---|
| `lecture` | The lecture number, or a range like `2-3` for a topic that takes several lectures. Leave blank for exams and holidays. Rows with "exam", "midterm", "final" or "quiz" in the topic appear in red. |
| `date` | Always `YYYY-MM-DD`, like `2027-09-08`. Leave blank if undecided, and the page shows "TBA". If no row has a date, the page shows lecture numbers instead. |
| `topic` | Required. Keep it short so it fits on one line. |
| `slides`, `notes`, `recording`, `reading` | A file name from `materials/`, or a full `https://` link. Leave blank if there isn't one. |

Rows appear in the order you write them. Every row needs the same number of commas as the first row. **Put quotes around any text that contains a comma.**

## Other common changes

- **Change office hours or staff:** edit `staff.yml`. Anyone whose role includes "Instructor" or "Professor" is also named on the homepage. For a photo, upload it to `materials/` and add `photo: "name.jpg"`.
- **Change the class time or location:** edit `course.yml`. Keep the quotes around the text.
- **Add a course image:** upload a plot, diagram or photo to `materials/` and add `image: "name.png"` to `course.yml`. It appears at the top of the course page and on the homepage. Use one from the course itself, and only if you have the right to publish it.
- **Edit the overview, grading policy or resources:** edit the `.md` file. Use `###` for headings and `[text](https://link)` for links. To link to an uploaded file, write `[text](materials/file.pdf)`.
- **Write maths:** put it between double dollar signs, like `$$x^2$$`, even in the middle of a sentence. This works in `.md` files.
- **List an older website:** add a row to `external-courses.csv` with the semester, title and full web address.

## Never put these in this repository

- **Anything private:** student names, grades, submissions, or solutions that haven't been released. Assume everything here is public. Deleting a file does not remove it from the history. Use the university's LMS instead.
- **Recordings and large files:** host them elsewhere and add a link. Keep each file under 20 MB.

## If something goes wrong

Every change is checked. If there is a mistake, the check fails and lists what to fix:

```
courses/monsoon-2027/machine-learning/schedule.csv: row 6, date: "08/09/27" isn't a
valid date. Write it as YYYY-MM-DD, like 2027-08-23.
```

On GitHub, open the *Actions* tab and click the failed check to see the message. One mistake holds back updates for every course, so fix it soon.

- **Dates keep changing:** Excel rewrites dates when it saves. Edit the file on GitHub or in a text editor instead, or format the column as text.
- **"isn't in materials/":** the name must match exactly, including capital letters.
- **To undo a change:** open the file on GitHub, choose *History*, and copy back the earlier version.

## Extra rules for AI assistants

- Change only the course you were asked about. Don't touch the shared design (`_layouts/`, `_plugins/`, `assets/`, `_config.yml`) unless explicitly asked to change the design for all courses.
- Never invent dates, links, names, office hours or grading weights. Ask, or leave the field blank.
- When creating a course, remove every piece of sample text you can't replace.
- When repeating a course, clear old dates, recordings and staff unless told to keep them.
- Keep existing column headings and file names. Quote CSV text that contains commas.
- After editing, run `bundle exec jekyll build` if Ruby is available and fix anything it reports. If you can't run it, say so.
- Show the person what changed before committing or pushing.

## For whoever maintains the design

| File | Purpose |
|---|---|
| `_layouts/course.html` | The one page design used by every course |
| `_layouts/home.html` | The homepage list of courses |
| `_layouts/default.html` | Header and footer |
| `assets/style.css` | Colours, fonts and spacing |
| `_plugins/courses.rb` | Reads the course folders and checks them for mistakes |
| `.github/workflows/check.yml` | Runs the check on every change |

To preview the site, install Ruby 4.0 or newer, then run `bundle install` once and `bundle exec jekyll serve`. Open <http://localhost:4000>.

Old courses use the current design too. You can add new optional fields and columns, but don't rename or remove existing ones, or older courses will stop working.
