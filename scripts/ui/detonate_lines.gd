class_name DetonateLines
extends RefCounted
## What HaloWisp says about a Detonate (DetonateSayFx). {mult} = the Mult that was used, {hit} = what the card
## hit with, {damage} = all it did, {what} = what the card counted (Burn, Poison...).

## The first ones of a run: what happened, in simple words.
const FULL: Array[String] = [
	"Kaboom! x{mult} Mult hit as x{hit}: {damage} damage.",
	"See that? Detonate turned x{mult} into x{hit}. {damage} damage!",
	"That's a Detonate, genius. x{mult} becomes x{hit}: {damage} damage.",
	"You saved up x{mult}, it blew up as x{hit}. {damage} damage!",
]
## Instead, when the card counts something.
const FULL_COUNT: Array[String] = [
	"All that {what} just went boom. x{mult} hit as x{hit}: {damage} damage.",
	"{what} plus a Detonate? Rude. x{hit} Mult, {damage} damage.",
]
## After it, when the Mult went back to x1.
const OVER := " Now it starts over."
## Nothing was saved up.
const EMPTY: Array[String] = [
	"Boom. With x1 Mult. Build it up first, champ.",
	"You blew up nothing. Play cards that fit first, then Detonate.",
]
const SHORT: Array[String] = [
	"BOOM! {damage}!",
	"{damage}! Bye bye, Mult!",
	"Kablooey! {damage}!",
	"Big bang! {damage}!",
	"Ooh, sparkly! {damage}!",
	"{damage}! My ears!",
	"There goes x{mult}! {damage}!",
	"Worth it! {damage}!",
]
