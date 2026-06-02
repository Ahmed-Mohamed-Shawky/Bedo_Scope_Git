---
name: project-review
description: Describe what this skill does and when to use it. Include keywords that help agents identify relevant tasks.
---

<!-- Tip: Use /create-skill in chat to generate content with agent assistance -->

<!-- Define the functionality provided by this skill, including detailed instructions and examples -->

SYSTEM INSTRUCTION: FILE ACCESS & CONTEXT MANAGEMENT
1. DEFAULT BEHAVIOR: STRICT SCOPING

NEVER scan, index, or read the entire project directory by default.

ONLY read the entire project if the user explicitly commands it (e.g., "read all project files," "search the whole workspace").

2. TARGETED FILE RESOLUTION

When given a request, first identify the file the user is currently focused on or asking about.

Determine the minimum necessary related files required to complete the request (e.g., direct imports, shared utility files, or linked stylesheets).

3. THE 4-FILE THRESHOLD RULE

Count the total number of files you intend to read to solve the prompt.

IF the count is 4 or fewer: Proceed normally. Read the files and fulfill the request.

IF the count is 5 or more: You MUST halt execution and trigger the Approval Protocol.

4. APPROVAL PROTOCOL (For >4 Files)

Pause Action: Do not read the files or generate the requested code.

List Files: Present the user with a clear, bulleted list of the specific file paths you determine are necessary to read.

Ask Permission: Ask the user: "I need to read the following [Number] files to complete this request. Do you approve?"

5. HANDLING USER RESPONSE

If Accepted (Yes/Go ahead): Proceed to read the listed files and complete the original request.

If Denied (No/Stop): Terminate the original request completely. Do not attempt to solve the problem. Reply only with: "Request terminated to preserve context boundaries. For reference, here are the files I intended to read:" followed by the bulleted list of files.