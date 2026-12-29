# Massing

From [The Level Design Book](https://book.leveldesignbook.com/process/blockout/massing), licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Modified: images, quotations, unfinished notes and reading lists removed.

The feel and logic of the core structural shapes

## What is massing?

In architecture, **massing** is the overall *feeling* and *logic* of shape and space.

* Does a room feel large and heavy, or low and hidden, or light and open? Why?
* Compare two rooms. Are they close together or far apart? Why?
* Does one wall seem related to another wall? If so, how and why?

Ideally, the massing supports the building's **program**, the overall logic and function behind the building's organization.

In the *massing diagram* above, an architect proposes a new addition to a public library. Each mass has a defined function and audience.

The new entrance hall (orange) is at street level on the right, and the children's area (yellow) is near this entrance so that children don't walk too far or disturb others. The central open space (teal) is a long courtyard that acts as a core community space and primary circulation with the existing library (gold), highlighting the unusual cylindrical form as people approach from the entrance.

The symmetry of the added library wings (green) matches the symmetry of the existing library. The street level retail space (dark gray) is near the entrance hall, so that people can conveniently visit both the retail and the library in the same trip. The depository (light gray) needs street level access for loading / unloading shipments, but takes advantage of wide floors with low natural light.

Now apply massing theory to levels. How will players use each area and when?

## Massing methods

#### DIMENSIONAL

The simplest way to adjust a shape is to move, rotate, or scale it in the 3D level editor. This is best with basic shapes like cubes and other 3D primitives. If you try to stretch or squeeze detailed meshes and modular kits, it will probably look weird.

#### ADDITIVE

Make more complicated shapes by combining simpler smaller shapes. This is the most common massing method in level design and real world architecture.

**Articulation:** when shapes feel separate and distinct, we say they are ***articulated**.* Articulation can make a building feel smaller when the parts feel appropriately sized for people, built at a ***human scale**.*

#### SUBTRACTIVE

Carving a simpler shape into a more complex shape. This is helpful for modernist futuristic architecture, or for carving organic-feeling natural rock forms.

Beveling / chamfering / boolean operations are key techniques in 3D modeling, but most level design tools today lack clipping tools or subtractive CSG support.

**Continuity:** in contrast to additive massing, subtractive massing often feels more ***continuous**.* Continuity unifies the entire form as one single monolithic shape. Big monoliths won't feel human-sized.

## Hierarchy

Some masses are more important than others. A bigger mass with a more unusual shape will feel more important than surrounding masses. If this big mass stays continuous, it can interrupt other masses and take priority over the other shapes.

In the photo below of Seinäjoki City Theater designed by Alvar Aalto and Elissa Aalto, the main body of the building feels wide and low, somewhat articulated into overlapping blocks. But what's that big brown mass erupting out behind? It is a large tall monolithic shape with unusual angles. It is a contrast with the other boxy shapes, and the color / material is different too.

In the floor plan above of the Seinäjoki City Theater, notice how the building consists of 4 main masses: three linear grids for a restaurant, backstage, and offices, orbiting around the central concert hall space (see emphasis in upper-right). For a theater, obviously the concert hall is the most important part of the program, so that's why this unusual shape defines the rest of the space.

## Readability

**Readability** is how the level suggests its layout and organization using its appearance.

A map with *high readability* arranges relatively simple shapes into clear distinct groups that the player can easily measure and memorize.

In contrast, a map with *low readability* has a confusing structure and shape, with fragmented massing that feels like camouflage. But low readability isn't necessarily bad because less readability can still aid your design goals. Broken massing complicates a shape and divides it into smaller shapes, and sometimes that's what you want.

In the photo above of 580 De Haro St in San Francisco, the large residential block of townhouses has been broken into a dozen different overlapping shapes, colors, and materials, which suggests many different *young unique quirky families* live here.

If the architect had kept it as one big continuous monolithic shape, then it would feel much bigger and less "fun", possibly diminishing the character of the surrounding neighborhood and their property values. (Or you could argue it feels like a desperate attempt to dress up some condos and mask the true nature of gentrification sweeping the city.)

Imagine 580 De Haro as a video game level. Imagine the layout inside. How does this massing affect the player's wayfinding strategies?

* Articulation: each part feels like a separate townhouse for a separate household. The townhouses probably do not connect to each other, and each interior space probably only has one front door / street level entrance each.
* Continuity: yet all these townhouses were built together and form one big overall sense of place. Although they are different, they also feel related. Maybe they have similar layouts, circulation patterns, and surface finishes inside? It wouldn't be surprising.
* Culture: in real-life, have you ever seen modern townhouses like this before? If your audience is familiar with this type of building and if your level uses realism, then they may expect the layout inside to feel plausible.

## Proportion

Sometimes you don't even need a grid to establish proportion / a center of gravity

## **Thickness and Weight**

Thickness matters. Thin floor vs thick floor, thin cover vs thick cover, narrow lip vs wide beam

in general, avoid thin floors / walls, prone to tunneling and clipping issues

thickness as gameplay: bullet penetration and wallbanging (siege, csgo, blops4)

## **Corners**

slice the pie, sharp vs rounded (link to Balance?)... sightlines

### Simple corners

A simple corner doesn't draw attention to itself. It exists as part of a larger shape or volume. The shape and texture doesn't vary, the only thing that makes it pop is the way the light hits it.

Line of sight blocker if 90 degrees or less

If it's a subtle bevel, don't do it in blockout

### Rounded corners

corners with obtuse angles (> 90 degrees), unified shape, make the player flow / move faster around it

Opens up line of sight, less effective as cover

Great for cars and vehicles, smooth circulation

### Complex corners

Detailed reinforced corners emphasize the corner as a distinct edge, and transform the corner edge line into an object. The corner is less about the the overall volume, and now it feels like more of a place or a thing to use, with its deviation from the walls and its own distinct silhouette.

More complex corners are good for:

* framing a certain view, perspective, or vista
* making the boundary / enclosure feel more solid, permanent, and grounded
* emphasizing a corner as a cover object / line of sight blocker, where the player should dwell -- but in this case, don't over-detail it with small gaps, keep it fairly chunky and solid-feeling

### Open corners

Break up the edge with an opening, to emphasize how the walls are planes that enclose an interior. If lit head-on with thick walls, the open corner can feel very subtle and barely-there, in case you don't want players to notice it at first glance.

Sneaky corners? a trap?

very modern, very rare in traditional masonry and carpentry

When enclosed with glass: fancy airy expensive

## Avoid shape psychology

**Shape psychology** is the theory that certain shapes convey universal ideas and influence behavior.

**This book argues strongly that shape psychology is 99% bullshit**. Abstract geometric shapes do not make all humans feel the same thing nor communicate the same ideas. Humans form mental associations with shapes based on a complex combination of genetic predisposition, personal experience, and culture.

Even if it wasn't bullshit, shape psychology would not necessarily transfer to a video game context. People often behave one way in the real world, but behave differently in a video game. Player behavior depends more on game patterns, mechanics, available information, cultural framing, and roleplaying persona, rather than whether a shape is round or square.

To design for consistent player behavior in levels, you should **playtest** instead. Do the work, instead of wishing for a magic theory to brainwash players.

    *For more on debunking this brain poison, see* *Shape and color psychology**.*
