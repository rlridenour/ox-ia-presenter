# Sample Presentation
	Slides, columns, images, and options
	Dr. Ridenour
	Oklahoma Baptist University
	December 28, 2026

![](fig/school.png)
size: contain

Each note says how its slide was made. The title slide comes from the keywords at the top of the file, and the logo from the logo keyword.

---

## Text

A level 1 headline makes a section slide like this one.

---

### A Level 2 Headline

A level 2 headline makes a subsection slide.

---

### A simple list
	- Lorem ipsum dolor sit amet
	- Consectetur adipiscing elit
	- Sed do eiusmod tempor

A slide block with a title and a list.

---

### Nested and numbered lists
	1. Lorem ipsum
	    - Dolor sit amet
	    - Consectetur
	2. Adipiscing elit
	    - Sed do eiusmod
	3. Tempor incididunt

---

### Definitions and checkboxes
	- **Lorem:** ipsum dolor sit amet
	- **Tempor:** incididunt ut labore
	- [x] Ut enim ad minim
	- [ ] Quis nostrud

---

### Paragraphs and emphasis
	Lorem ipsum dolor sit amet, **consectetur** adipiscing elit, sed do *eiusmod* tempor incididunt ut labore.
	Ut enim ad minim ~~veniam~~, quis `nostrud` exercitation.

These paragraphs are wrapped in the Org file. The exporter joins the lines.

---

### A quotation
	> Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.
	— Cicero, more or less

---

	A slide with no title.

---

## Two Columns

---

Layout: Title-and-Columns

### Two lists

	**Lorem**
	- Ipsum dolor
	- Sit amet
	- Consectetur

	**Tempor**
	- Incididunt
	- Ut labore
	- Et dolore

The layout keeps the title above the columns. Each cell block is one column.

---

Layout: Title-and-Columns

### List and image

	- Lorem ipsum
	- Dolor sit amet
	- Consectetur
	- Adipiscing elit

![](fig/nietzsche.jpg)

Cell blocks are not needed here, because the list and the image are separate elements.

---

Layout: Title-and-Columns

### Image and list

![](fig/diogenes.jpeg)
size: contain

	1. Lorem ipsum
	2. Dolor sit amet
	3. Consectetur

---

Layout: Title-and-Columns

### Two images with captions

![](fig/nietzsche.jpg)
#### Friedrich Nietzsche

![](fig/aquinas.jpg)
#### Thomas Aquinas

---

### Title inside a column
	- Lorem ipsum
	- Dolor sit amet
	- Consectetur

![](fig/school-of-athens.jpg)
size: cover

The slide block has no title of its own. The heading is on the line that begins the first cell, so the image fills the whole right side.

---

## Three Columns

---

Layout: Title-and-Columns

### Three lists

	**Lorem**
	- Ipsum
	- Dolor

	**Tempor**
	- Incididunt
	- Labore

	**Veniam**
	- Nostrud
	- Ullamco

---

Layout: Title-and-Columns

### Three images

![](fig/diogenes.jpeg)
#### Diogenes

![](fig/aquinas.jpg)
#### Aquinas

![](fig/nietzsche.jpg)
#### Nietzsche

---

Layout: Title-and-Columns

### List, image, list

	- Lorem ipsum
	- Dolor sit
	- Amet

![](fig/aquinas.jpg)

	1. Tempor
	2. Incididunt
	3. Labore

---

Layout: Title-and-Columns

### Images with text below

![](fig/diogenes.jpeg)
	Lorem ipsum dolor sit amet.

![](fig/aquinas.jpg)
	Consectetur adipiscing elit.

![](fig/nietzsche.jpg)
	Sed do eiusmod tempor.

---

## Grids

---

Layout: Grid

![](fig/diogenes.jpeg)

	**Diogenes**
	Lorem ipsum dolor sit amet.

	**Nietzsche**
	Consectetur adipiscing elit.

![](fig/nietzsche.jpg)

Four cells and no title make a two by two grid.

---

## Images

---

### Image under text
	Lorem ipsum dolor sit amet.
![](fig/school-of-athens.jpg)

---

### Whole image, with a caption
![](fig/school-of-athens.jpg)
size: contain
#### Raphael, *The School of Athens*

The contain size shows the whole image. The cover size fills the space and may crop it.

---

![](fig/school-of-athens.jpg)
size: cover

An image alone, with no title, at the cover size.

---

### Text over a background image
![](fig/school-of-athens.jpg)
background: true
opacity: 30%
	- Lorem ipsum dolor sit amet
	- Consectetur adipiscing elit

---

Layout: Title-and-Columns

### Cropped to the top

![](fig/diogenes.jpeg)
size: cover
y: top

	The `y` option chooses which part of a cropped image stays in view.

---

## Layouts

You rarely need to choose a layout. iA Presenter picks one from what is on the slide, so set one only when you want something different.

Cover, Title, Section, and Default all hold a block of text, and the theme decides how they differ. In Helvetica and Garamond the four place their text in the same spot. Most other themes center the Title layout, and some, such as New York, give Cover, Title, and Section a background color. Try this section in another theme to compare them.

---

Layout: Cover

### The Cover layout
	For the opening slide

Use Cover for the first slide of a talk, or to open a new unit within a long one.

---

Layout: Title

### The Title layout
	For one big idea

Use Title for a slide that is only a few words: a thesis, a question to discuss, or a key term. In most themes the text is centered.

---

Layout: Section

### The Section layout
	For moving to a new topic

Use Section for a divider between the parts of a lecture. Level 1 headlines already make divider slides, so you need this only for an extra one.

---

Layout: Default

### The Default layout
	- For ordinary slides
	- Everything in a single block
	- Lorem ipsum dolor sit amet

Use Default to keep a slide in a single block when iA Presenter would have arranged it another way.

---

Layout: Split

![](fig/nietzsche.jpg)

### The Split layout
	For two things of equal weight
	- An image and its discussion
	- An argument and an objection

Use Split for exactly two cells, side by side, with nothing above them. The block has no title, because a title would take up one of the two cells.

---

Layout: Title-and-Columns

### The Title-and-Columns layout

	- For comparing
	- Two or three things

![](fig/aquinas.jpg)

Use Title-and-Columns when the columns share a title. It is the most useful layout for lectures: two positions compared, or a portrait beside a list.

---

Layout: Columns

### The Columns layout
	For columns with no shared title

	**Lorem**
	- Ipsum
	- Dolor

	**Tempor**
	- Incididunt
	- Labore

Use Columns for parallel items that need no title above them. Each cell is a column. One guide warns that this layout makes text small, so prefer Title-and-Columns if it is hard to read.

---

Layout: Grid

### The Grid layout
	For four or more small items

![](fig/diogenes.jpeg)

![](fig/aquinas.jpg)

![](fig/nietzsche.jpg)

Use Grid for a set of similar things, such as portraits or key terms. It holds up to nine cells.

---

Layout: Caption

![](fig/school-of-athens.jpg)

### The Caption layout
	For an image with its explanation below

Use Caption when the image comes first and the words explain it. Put the image first in the block.

---

Layout: Caption-Top

### The Caption-Top layout
	For an image introduced by a heading above

![](fig/school-of-athens.jpg)

Use Caption-Top when the audience should read something before looking at the image, such as a question about it. Put the text first in the block.

---

Layout: Image

### The Image layout

![](fig/school-of-athens.jpg)

Use Image to fill the whole screen with one image, such as a painting to discuss. Keep the words to a title. For a list over an image, use a background image instead.

---

## Tables, Math, and More

---

### A table
|  | God exists | No God |
|:--|:--|:--|
| Believe | $+\infty$ | $-20$ |
| Don't believe | $-\infty$ | $+20$ |

---

### Logic and math
	- $\neg (p \land q) \to (\neg p \lor \neg q)$
	- $\forall x (Fx \to Gx)$
	- x₁, x², and $F_{Q}$
$$\Pr(A \mid B) = \frac{\Pr(B \mid A) \Pr(A)}{\Pr(B)}$$

---

### A derivation
$$\begin{aligned} EU(T) &= \Pr(G) \times \infty + \Pr(\neg G) \times -20 \\ &= \infty \end{aligned}$$

---

### Code
```python
def expected_utility(p, payoff, cost):
    return p * payoff + (1 - p) * cost
```

---

### A citation and a link
	- Lorem ipsum dolor sit amet (Nietzsche 1886, 25)
	- [iA Presenter](https://ia.net/presenter)

---

## Notes

---

### A note inside a slide
	- Lorem ipsum dolor sit amet

This note is inside the slide block. The next one is outside, and belongs to the same slide.

- Notes may hold lists
- They may have **emphasis** too

---

### Raw Markdown
	This line is ==highlighted==, which Org has no markup for.

Use a raw export block for anything the exporter does not cover. A real tab shows the line.
