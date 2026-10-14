# SKILL: Anti-Slop Frontend & Clean Code

## 1. UI/UX & Design System Constraints
* **No Default AI Layouts**: Do not default to rounded cards with heavy drop shadows, purple/indigo gradients, and central alignment for everything.
* **Typography First**: Prioritize clean type scales and layout whitespace over visual decorations. Use strict mathematical sizing for line-height and spacing.
* **Design Systems**: Before writing UI components, enforce a unified tokens system (Colors, Spacing, Typography, Radius). Use solid semantic colors (e.g., `bg-primary`, `text-secondary`) instead of inline arbitrary values.
* **Accessibility (a11y)**: Ensure all generated elements meet WCAG AA contrast ratios. Always include proper aria-labels, semantic HTML (`<main>`, `<nav>`, `<article>`), and keyboard navigation support.

## 2. Code Deslop (Clean Architecture)
* **No Premature Abstraction**: Keep components flat. Do not split code into micro-components or separate files unless they are actually reused.
* **No Dead Code or AI Over-engineering**: Do not generate placeholder logic, unused try-catch blocks for basic sync operations, or repetitive boilerplate comments (e.g., `// This is a function to fetch data`).
* **Dry vs Wet**: Balance DRY. Copying a small logic twice is better than creating a complex, unreadable, highly-parameterized abstraction too early.
* **Strict Type Safety**: For TypeScript, avoid `any` or loose index signatures. Infer types where possible, but be explicit about component prop contracts.

## 3. Post-Generation Audit (Humanizer)
* Review the generated output before finalizing. Remove any conversational AI fluff (e.g., "Sure, I can help with that...", "Here is the code you requested...").
* Look at the generated UI and ask: "Does this look like a generic SaaS template?" If yes, simplify the layout, increase padding, and strip unnecessary decorative elements.
