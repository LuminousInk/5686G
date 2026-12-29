# Lighting for darkness

From [The Level Design Book](https://book.leveldesignbook.com/process/lighting/darkness), licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Modified: images, quotations, unfinished notes and reading lists removed.

how to light night / evening scenes for dark mood while preserving readability

When lighting scenes for night or shadowy low light conditions, game developers generally follow the film industry convention ("Hollywood Darkness"): **make it feel dark, but don't actually make it dark.**

Early filmmakers shot their night scenes with a "day-for-night" technique: film in the early morning and artificially darken the image with a blue filter. Today, artificial lighting and better cameras mean contemporary filmmakers can shoot "night-for-night" scenes too. Some cinematographers (e.g. Steve Yedlin for *Knives Out (2019)*) even combine both techniques, compositing day-for-night and night-for-night shots together to create an impressionistic look.

If we light our level "accurately" with pitch-black darkness, then players can't see where to go and become frustrated.

 *This page builds on terms and concepts from the main* *Lighting* *page.*

## General night setup

In real-life, moonlight is white (reflected light from the sun)... In film and games, moonlight is blue-ish. Full moon will cast stark projected shadows, cloudy evenings will cast few shadows

Fill lights = dim subtle blueish point lights with no shadows and soft falloff

Don't apply flat ambient to all shadows; you want SOME shadows to terminate into 0% black, or else you're not using the full dynamic range. Use directional ambient

Remember: don't rely on dark albedo textures to darken the scene! Let the lights create the sense of darkness. If you burn shadows into your textures,  your textures will be less reusable and harder to relight, and you will force your lighting into overbright ranges to compensate.

Rim lighting to emphasize silhouettes while leaving most of the subject in shadow

With so much reliance on blue, blorange is common, but try to avoid vanilla blorange by introducing a third color or tweak hue ranges

In the image above from Overwatch 2, note the brightness, contrast, and color palette in the night time lighting scenario (bottom-right). What makes a night scene feel like a night scene?

* it's actually pretty bright; what makes it feel dark is increased contrast and specular
* characters are darker silhouettes vs. brighter horizon
* it's not just boring blorange; there's a lot of purple and yellow mixed in

## Against "Hollywood darkness" in games

Lighting your game in a "Hollywood darkness" style results in a more polished commercial feel that matches popular mainstream visual culture.

As in film, some artists purposely want to avoid this style and its implications. If that type of mood isn't appropriate for your project's experience goals (i.e. you want to make something disconcerting, confusing, jarring, visually experimental) then you may wish to disregard much of the advice on this page.

### Lighting as mechanic

Games with heavy use of dynamic lighting and flashlights, especially horror games, may want to selectively let high tension scenes go to pitch black darkness.
