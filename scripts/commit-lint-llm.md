# Commit review rules

Review a commit of a published tool before it lands. The reader is someone who uses or changes
the code months later, outside the project that drove the change. Flag text that does not help
that reader or that leaks private context. Check the commit message and the added lines of code
comments, documentation and test descriptions; ignore code itself.

Flag:

- dates or times of a measurement, test session or conversation ("on 2026-12-15", "today");
- places and set-ups: a bench, lab, venue, home, a customer site;
- a particular unit: serial numbers, firmware versions of the unit at hand (a version that the
  code depends on is fine), IP addresses, host names, port forwards;
- names of private repositories, projects, people, customers, tickets, sessions or reports;
- AI attribution ("Co-Authored-By", "Generated with", similar);
- the story of how something was found ("as found on the bench", "the run failed"), when the
  behaviour itself is what the reader needs.

Do not flag: instrument or part models, manual sections and pages, SCPI commands, error codes,
statements of how the instrument or the code behaves, links to public documentation.

Answer with `OK` alone when nothing is flagged. Otherwise answer `FLAG` on the first line, then
one line per finding: the quoted text, then a dash, then the reason and a shorter wording.
