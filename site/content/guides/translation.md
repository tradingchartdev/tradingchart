---
title: "Translate the chart into any language"
menu: "Translation"
description: "Show the menus, buttons and settings of the trading screen in your own language with one function. Works with every translation package."
---
All words on the trading screen can be in another language. You need one function: it gets the English text and gives back yours.

{{shot translated_picker|The screen in German}}

<p class="actions"><a class="button" href="/live/?sample=translation" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/translation">All the code</a></p>

## A table is enough

{{code translation#words}}

What is not in the table stays English. So you can begin with ten words and add more later.

## With a translation package

If your app has one already, call it in that function. Use the English text as the key.

## Numbers in a text

Some texts have a number in them. Then the function gets a place holder: `Hide level {n}`. Keep `{n}` in your translation, wherever it belongs in your language. The screen puts the number there.

## Find all the words

For a while, let the function print what it does not find. Then click through the screen, and you have your list.

## Names stay names

Names that you or the user gave, such as those of symbols and lists, are not translated.

## Next

{{cards /guides/labels-and-crosshair /guides/own-buttons}}
