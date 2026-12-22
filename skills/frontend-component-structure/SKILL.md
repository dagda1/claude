---
name: frontend-component-structure
description: What files a component needs, its shape, whether it earns its place, and reuse, in Harbour frontend
triggers:
  - model
  - user
---

# Component Architecture

## Required files

Every component:

1. `Component.tsx` — implementation
2. `styles.ts` — the component's styles (see `frontend-mui-theming` skill), when it has any.

Pages and `packages/component-library` components also:

3. `Component.stories.tsx` — Storybook stories for all variants (see `frontend-storybook` skill)

## Shape

- Components use named function declarations.
- Export a component only when another module imports it; keep file-local child components private.
- Props are an `interface` named `<Component>Props`.
- Styles come from `./styles` as `sx`.
- One responsibility. Split by extracting a child component.

```tsx
import { useLocale } from '@harbour/translator';
import Box from '@mui/material/Box';
import Typography from '@mui/material/Typography';

import { sx } from './styles';

interface TeamSummaryProps {
  teamName: string;
  memberCount: number;
}

export function TeamSummary({ teamName, memberCount }: TeamSummaryProps): JSX.Element {
  const { translate } = useLocale();

  return (
    <Box sx={sx.container} data-testid="team-summary">
      <Typography variant="h6">{teamName}</Typography>
      <Typography sx={sx.count}>{translate('team.memberCount', { count: memberCount })}</Typography>
    </Box>
  );
}
```

## Does it earn its place

- **Deletion test.** Imagine deleting the component or hook. If the complexity vanishes,
  it was a pass-through: inline it. A component that only forwards props, or a hook that
  only calls another hook and returns its result, fails. A query hook that owns the key,
  URL and Zod parse (see `frontend-api-calls`) passes. If the complexity reappears across several callers,
  it stays.
- **A seam needs two consumers.** Do not add a prop, a variant, a wrapper or an
  abstraction for one caller. One consumer is a hypothetical seam; two is a real one.
- **Props are the interface, and the test surface.** If a test needs to reach past the
  props or the rendered DOM, the component is the wrong shape (see `tdd`).

## Reuse before building

1. Search `packages/component-library` (`Table2`, `SearchInput`, `ConfirmDialog`,
   `BasicLayout`, `MaxWidthContainer`, `StatusChip`).
2. Search the feature packages and the other apps for the same pattern.
3. When an existing component covers most of the need, extend it with an optional prop
   (see `frontend-no-boolean-params`). Never copy component code.
4. When the same component is needed in a second app or package, move it to
   `packages/component-library` rather than duplicating it.

Route components are lazy-loaded (see `frontend-bundle-imports`).
