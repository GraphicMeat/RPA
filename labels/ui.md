Design first, then build. Before writing UI code:
- List every client the feature renders on (desktop, phone, web) and where it lives in each (file and component).
- Give every hover-only element a tap equivalent; an opened state gets its own visible close control.
- Follow the project's existing design system and match the neighbouring screens.
- Make a sketch: an HTML mock or screenshots of a throwaway prototype, at desktop width and at 375px.
Then ask the operator to approve the design with your question tool (AskUserQuestion), offering approve plus the real design choices, and wait for the answer. Do not implement until the design is approved.
