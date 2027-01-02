# Test rule

Apply this rule when you plan, write or review a test.

- A new test runs real behavior. It gives an input to a function, script, route or component. It checks the output or the effect.
- A new test names the failure that it catches.
- Add a test only for distinct acceptance behavior or a credible failure. Use the smallest sufficient set.
- Do not add redundant permutations, assertions that mirror the implementation, or coverage and count targets.
- Do not write or ask for a test that only compares text: the words of a skill, document, prompt or page copy. An import or a render does not change this.
- A change of text only needs no new test.
- A text check is permitted only for safety or for a known break. One comment line in the test names which one.
- Known cost: an edit can delete a rule from a skill and no test shows it. The review must find it.
