---
name: Hyperlocal Professional Exchange
colors:
  surface: '#fbf9f8'
  surface-dim: '#dcd9d9'
  surface-bright: '#fbf9f8'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f5f3f3'
  surface-container: '#f0eded'
  surface-container-high: '#eae8e7'
  surface-container-highest: '#e4e2e1'
  on-surface: '#1b1c1c'
  on-surface-variant: '#454652'
  inverse-surface: '#303030'
  inverse-on-surface: '#f2f0f0'
  outline: '#767683'
  outline-variant: '#c6c5d4'
  surface-tint: '#4c56af'
  primary: '#000666'
  on-primary: '#ffffff'
  primary-container: '#1a237e'
  on-primary-container: '#8690ee'
  inverse-primary: '#bdc2ff'
  secondary: '#5b5f61'
  on-secondary: '#ffffff'
  secondary-container: '#e0e3e6'
  on-secondary-container: '#626567'
  tertiary: '#002103'
  on-tertiary: '#ffffff'
  tertiary-container: '#003909'
  on-tertiary-container: '#5aa958'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#e0e0ff'
  primary-fixed-dim: '#bdc2ff'
  on-primary-fixed: '#000767'
  on-primary-fixed-variant: '#343d96'
  secondary-fixed: '#e0e3e6'
  secondary-fixed-dim: '#c4c7ca'
  on-secondary-fixed: '#191c1e'
  on-secondary-fixed-variant: '#44474a'
  tertiary-fixed: '#a3f69c'
  tertiary-fixed-dim: '#88d982'
  on-tertiary-fixed: '#002204'
  on-tertiary-fixed-variant: '#005312'
  background: '#fbf9f8'
  on-background: '#1b1c1c'
  surface-variant: '#e4e2e1'
typography:
  display-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 48px
    fontWeight: '700'
    lineHeight: 56px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  title-lg:
    fontFamily: Inter
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  body-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  label-lg:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  base: 8px
  xs: 4px
  sm: 12px
  md: 16px
  lg: 24px
  xl: 32px
  xxl: 48px
  container-max: 1280px
  gutter: 24px
---

## Brand & Style

This design system is built on a foundation of **Modern Corporate** reliability with a **Material 3** influence. It targets two distinct users: homeowners seeking immediate help and skilled tradespeople managing their livelihood. 

The aesthetic prioritizes **trustworthiness, clarity, and efficiency**. The UI avoids visual noise, utilizing heavy whitespace and a systematic approach to hierarchy. While the backbone is professional and structured, the use of large corner radii and soft shadows introduces a contemporary startup warmth that makes the technology feel approachable rather than purely transactional.

**Design Pillars:**
- **Utility First:** Information density is optimized for quick decision-making.
- **Reliability:** Solid blocks of primary color and rigorous alignment convey stability.
- **Human-Centric:** Soft edges and legible typefaces reduce the stress of emergency home repairs.

## Colors

The palette is anchored by a deep Indigo, representing authority and experience. 

- **Primary (#1A237E):** Used for key actions, brand touchpoints, and navigation headers.
- **Surface/Background (#F5F7FA):** A cool-toned blue-gray used for page backgrounds to reduce eye strain and provide a clean canvas for white cards.
- **Success/Tertiary (#2E7D32):** Specifically for "Matched" status, verified badges, and completed job indicators.
- **Emergency/Error (#D32F2F):** Reserved for urgent service requests and system alerts.

**Color Application:**
Maintain a 4.5:1 contrast ratio for all body text. Use low-opacity versions of the primary color (e.g., 8-12%) for subtle element backgrounds like active list items or hover states.

## Typography

This system uses a dual-font approach to balance personality and utility. 

**Plus Jakarta Sans** is used for headlines and titles. Its soft, modern geometry provides a welcoming "startup" feel that differentiates the product from legacy service directories.

**Inter** is used for all body text, labels, and data-heavy interfaces. It is chosen for its exceptional legibility at small sizes and its neutral, systematic appearance, which is critical for technical descriptions of plumbing or electrical work.

**Scalability:**
Headlines should collapse to their "mobile" variants on screens smaller than 600px. Labels should never drop below 12px to ensure accessibility for all age groups.

## Layout & Spacing

The design system follows an **8px grid system**. All dimensions, padding, and margins must be multiples of 8 (or 4 for fine-tuning).

**Grid Model:**
- **Desktop:** 12-column fluid grid with 24px gutters and 48px side margins.
- **Tablet:** 8-column fluid grid with 16px gutters and 24px side margins.
- **Mobile:** 4-column fluid grid with 16px gutters and 16px side margins.

**Layout Logic:**
Content is grouped in cards. On mobile, cards span the full width of the grid. On desktop, worker profiles and dashboards use a sidebar-main layout (Sidebar: 280px fixed; Main: fluid).

## Elevation & Depth

Visual hierarchy is achieved through a combination of **Tonal Layers** and **Ambient Shadows**.

1.  **Level 0 (Background):** #F5F7FA. The base surface.
2.  **Level 1 (Cards/Surfaces):** #FFFFFF. Used for the primary content containers. These use a very soft shadow: `0px 2px 4px rgba(26, 35, 126, 0.05)`.
3.  **Level 2 (Hover/Active):** Slightly lifted state. `0px 8px 16px rgba(26, 35, 126, 0.08)`.
4.  **Level 3 (Modals/Overlays):** Highest elevation. `0px 12px 32px rgba(0, 0, 0, 0.12)`.

Avoid using pure black for shadows; always tint them with the Primary Indigo to maintain a cohesive, "premium" feel.

## Shapes

The shape language is defined by **consistent, generous roundedness**. This echoes the Material 3 influence and creates an approachable interface.

- **Small Components (Buttons, Chips, Inputs):** 8px radius (standard).
- **Medium Components (Cards, Modals):** 16px radius (this is the system's signature).
- **Large Components (Sections, Hero containers):** 24px radius.

Interactive elements like Checkboxes and Radio buttons follow standard conventions (4px and circular respectively) to ensure pattern recognition.

## Components

**Buttons:**
- **Primary:** Solid #1A237E with White text. 8px radius.
- **Secondary:** Outlined with #1A237E or subtle Gray #E0E0E0 for lower emphasis.
- **Emergency:** Solid #D32F2F. Used exclusively for "Book Now - Emergency" or "Cancel Request."

**Worker Cards:**
Must feature a prominent white background with a 16px radius. The 'Match %' is displayed as a circular progress ring or a high-contrast chip using the Success Green (#2E7D32).

**AI-Assisted Inputs:**
Text fields should have a light-gray fill (#F5F7FA) and a 1px border that turns Primary Indigo on focus. Include a "Sparkle" icon to denote AI-powered suggestions or auto-completion of job descriptions.

**Tracking Timelines:**
A vertical or horizontal stepper. Active segments use the Primary Indigo; completed segments use Success Green; pending segments use light-gray dashes.

**Chips:**
Used for skill tags (e.g., "Licensed," "Insured"). These use a 50px radius (pill-shaped) with #F5F7FA background and #424242 text.