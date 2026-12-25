import type { Address } from "viem";
import { Gift } from "lucide-react";
import { useEffect, useState } from "react";
import type { Hex } from "viem";
import { generatePrivateKey, privateKeyToAccount } from "viem/accounts";
import { AkaraCard503aAbi, AkaraCard503aAddress } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { DAY, G, P, T, day, gd, SendLink, Pic, type Ctx, type Product, type View } from "../studio/kit";

const address = AkaraCard503aAddress[chain.id];
const load = (user: Address, at: bigint) => publicClient.readContract({ address: address!, abi: AkaraCard503aAbi, functionName: "look", args: [user, at], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const NOBODY = "0x" + "0".repeat(40) as Address, DESIGNS = ["Birthday", "Thank you", "Good luck", "Love"];
type Gift = Data["sent"][number];
const sample: Data = { time: T, pages: 1n, made: 63n, opened: 51n, given: G(21400), sent: [{ id: 62n, from: P(1), name: "Ada", message: "Happy birthday Tobi! Buy yourself something silly.", design: 0, amount: G(500), key: P(9), made: T - 86400n, openedBy: NOBODY, state: 0 }, { id: 40n, from: P(1), name: "Ada", message: "Thank you for the notes.", design: 1, amount: G(200), key: P(8), made: T - 900000n, openedBy: P(4), state: 1 }] };

function Front({ design }: { design: number }) {
  const bg = ["#ff5d8f", "#ffb703", "#2a9d8f", "#d62839"][design] ?? "#ff5d8f";
  return <svg viewBox="0 0 300 360" role="img" aria-label={DESIGNS[design] + " card"}><rect width="300" height="360" fill={bg} />{Array.from({ length: 22 }, (_, i) => <circle key={i} cx={i * 83 % 300} cy={i * 57 % 360} r={3 + i % 4} fill="#fff" opacity=".45" />)}<foreignObject className="bob" x="15" y="96" width="270" height="250"><Pic grid={[2, 1]} at={design === 0 ? 0 : 1} /></foreignObject>
    <text x="150" y="70" textAnchor="middle" fontSize="33" fontWeight="800" fill="#fff" style={{ fontFamily: "var(--display)" }}>{DESIGNS[design]}</text></svg>;
}

/** The page's own link, plus this card's secret. The part after # is never sent to any server. */
const linkTo = (id: bigint, secret: string) => location.href.split("#")[0] + "#card=" + id + "." + secret;
const spot = (key: string) => "pop-card:" + key.toLowerCase();
const saved = (key: string) => { try { return localStorage.getItem(spot(key)); } catch { return null; } };

/** Shows the card in the link if there is one, else your newest. */
function Pop({ mine, me, go }: { mine?: Gift; me: Address; go: Ctx<Data>["go"] }) {
  const [gift, setGift] = useState<{ card: Gift; secret: Hex }>(), [open, setOpen] = useState(false), [note, setNote] = useState("");
  useEffect(() => {
    const [, id, secret] = /^#card=([0-9]+)[.](0x[0-9a-f]{64})$/.exec(location.hash) ?? [];
    if (!id || !address) return;
    publicClient.readContract({ address, abi: AkaraCard503aAbi, functionName: "cardOf", args: [BigInt(id)], authorizationList: undefined }).then((card) => setGift({ card, secret: secret as Hex }), () => setNote("We couldn’t find that card. Check the link."));
  }, []);
  const card = gift?.card ?? mine;
  const unwrap = async () => {
    if (!gift || !address) return [];
    const hash = await publicClient.readContract({ address, abi: AkaraCard503aAbi, functionName: "openingHash", args: [gift.card.id, me], authorizationList: undefined });
    return [gift.card.id, await privateKeyToAccount(gift.secret).signMessage({ message: { raw: hash } })];
  };
  return <><button type="button" className={"pop" + (open ? " open" : "")} aria-label={open ? "Close the card" : "Look inside"} onClick={() => setOpen(!open)}><div className="inside"><p>{card?.message ?? "Your message goes here"}</p>{card && <b>{gd(card.amount)}</b>}<span>from {card?.name ?? "you"}</span></div><div className="front"><Front design={card?.design ?? 0} /></div></button>
    {gift && (gift.card.state ? <p>This gift has already been opened.</p> : <button type="button" className="first" onClick={() => go({ label: "Take my gift", done: "It’s yours. Enjoy", method: "openCard", args: unwrap, say: gd(gift.card.amount) + " goes to your wallet.", after: () => { setOpen(true); setGift({ ...gift, card: { ...gift.card, state: 1 } }); } })}>Take my gift</button>)}{note && <p className="bad" role="alert">{note}</p>}</>;
}

function view({ d, me, now, go }: Ctx<Data>): View {
  const newest = d.sent.find((c) => c.state === 0), secret = newest && saved(newest.key);
  return {
    scene: <Pop mine={d.sent[0]} me={me} go={go} />,
    stats: [["Cards made", String(d.made)], ["Opened", String(d.opened)], ["Given", gd(d.given)]],
    title: "Make someone’s day", text: "Tap the card to look inside. Yours takes a minute to make.",
    acts: [{ label: "Make a card", done: "Your card is ready", method: "makeCard", say: "Next, you’ll get a private link to send.", fields: [{ key: "name", label: "Your name", kind: "text", hint: "Ada" }, { key: "message", label: "Message", kind: "long", hint: "Happy birthday Tobi!" }, { key: "design", label: "Design", kind: "pick", start: "0", options: DESIGNS.map((name, i) => [String(i), name]) }, { key: "amount", label: "G$ inside", kind: "gd", hint: "200" }],
      args: (f) => { const made = generatePrivateKey(), key = privateKeyToAccount(made).address, out = [f.text("name"), f.long("message"), Number(f.int("design")), key, f.gd("amount")]; localStorage.setItem(spot(key), made); return out; }, spend: (f) => f.gd("amount") }],
    extra: newest && secret && <section className="panel"><h2>Your card is ready to send</h2><p>Only send this to the person it’s for. Whoever opens it first gets the G$.</p><SendLink label="Send the private link" text={newest.name + " made you a card."} url={linkTo(newest.id, secret)} /></section>,
    list: { title: "Cards you’ve sent", empty: "None yet. Who deserves one?", cards: d.sent.map((c) => { const key = saved(c.key); return { id: String(c.id), title: c.message, value: gd(c.amount), note: DESIGNS[c.design] + " · " + day(c.made), tag: ["Not opened", "Opened", "Taken back"][c.state], tone: c.state === 1 ? "good" as const : undefined,
      more: c.state === 0 && key ? <SendLink label="Send link again" text={c.name + " made you a card."} url={linkTo(c.id, key)} /> : undefined, acts: [c.state === 0 && now >= Number(c.made) + 30 * DAY && { label: "Take the G$ back", done: "G$ returned", method: "takeBack", args: () => [c.id] }] }; }) },
  };
}

export const product: Product<Data> = { address, abi: AkaraCard503aAbi, icon: Gift, load, sample, view,
  layout: [["desk",["words","scene"]],["letter",["next","extra","stats"]],["stamps",["list","how"]]],
  how: [
  "Pick a design, write your message and put G$ inside.",
  "You get a private link. The secret in it never leaves your phone and theirs.",
  "Whoever opens the link first gets the G$. Send it to one person, not a group.",
  "Lost the link or nobody opened it? After 30 days you can take the G$ back."
] };
