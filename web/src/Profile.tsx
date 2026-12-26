import { useState } from "react";
import { Link } from "react-router";
import { check, cleanUsername, photoURL, profileError, supabase, usernameProblem, type Person } from "./api";
import { AddFriend } from "./Friends";
import { canAddToHomeScreen, HomeScreenSteps } from "./HomeScreen";
import { RecommendationRow } from "./Recommendations";
import { useStore } from "./store";
import { Avatar, LinkRow, Page, PersonAvatar, PersonLabel, Section, Sheet } from "./ui";

export function ProfilePage() {
  const store = useStore();
  const [sheet, setSheet] = useState<"edit" | "add" | "homeScreen" | "delete" | null>(null);
  const me = store.me!;
  return (
    <Page title="Profile" right={<button onClick={() => setSheet("edit")}>Edit</button>}>
      <Section footer={store.myEmail && "Only you can see your email."}>
        <div className="row me">
          <PersonAvatar person={me} size={64} />
          <div><strong>{me.name}</strong><span className="muted">@{me.username}</span>
            {store.myEmail && <small>{store.myEmail}</small>}</div>
        </div>
      </Section>

      {store.incoming.length > 0 && (
        <Section title="Friend requests">
          {store.people(store.incoming).map((person) => (
            <div key={person.id} className="row spread">
              <Link className="plain" to={`/people/${person.id}`}><PersonLabel person={person} /></Link>
              <span className="buttons">
                <button className="pill" onClick={() => store.declineRequest(person.id)}>Decline</button>
                <button className="pill filled" onClick={() => store.acceptFriend(person.id)}>Accept</button>
              </span>
            </div>
          ))}
        </Section>
      )}

      {store.outgoing.length > 0 && (
        <Section title="Requests you sent">
          {store.people(store.outgoing).map((person) => (
            <div key={person.id} className="row spread">
              <Link className="plain" to={`/people/${person.id}`}><PersonLabel person={person} /></Link>
              <button className="pill" aria-label={`Cancel request to ${person.name}`} onClick={() => store.cancelRequest(person.id)}>Cancel</button>
            </div>
          ))}
        </Section>
      )}

      <Section title="Friends" footer={me.shows_friends
        ? "Anyone can see your list."
        : "Your list is hidden. You still appear on other people's lists if they show theirs."}>
        <button className="row action" onClick={() => setSheet("add")}>Add Friend</button>
        <LinkRow to="/friends">View Friend List</LinkRow>
        {store.blocked.length > 0 && <LinkRow to="/blocked">Blocked People</LinkRow>}
        {canAddToHomeScreen() && <button className="row action" onClick={() => setSheet("homeScreen")}>Add to Home Screen (iOS)</button>}
        <label className="row spread">Show My Friends
          <input type="checkbox" role="switch" className="switch" checked={me.shows_friends}
            onChange={(e) => store.setShowsFriends(e.target.checked)} />
        </label>
      </Section>

      <Section title="Your recommendations">
        {store.mine.length === 0 && <p className="row muted">Nothing yet</p>}
        {store.mine.map((rec) => <RecommendationRow key={rec.id} rec={rec} showsAuthor={false} />)}
      </Section>

      <Section>
        {/* In a new tab, so a half-written recommendation isn't lost. */}
        <a className="row" href="/privacy.html" target="_blank">Privacy Policy</a>
        <button className="row action destructive" onClick={() => supabase.auth.signOut({ scope: "local" })}>Sign Out</button>
        <button className="row action destructive" onClick={() => setSheet("delete")}>Delete Account</button>
      </Section>
      {sheet === "edit" && <EditProfile me={me} onClose={() => setSheet(null)} />}
      {sheet === "add" && <AddFriend onClose={() => setSheet(null)} />}
      {sheet === "homeScreen" && <HomeScreenSteps onClose={() => setSheet(null)} />}
      {sheet === "delete" && <DeleteAccount myID={me.id} onClose={() => setSheet(null)} />}
    </Page>
  );
}

function DeleteAccount({ myID, onClose }: { myID: string; onClose: () => void }) {
  const [failed, setFailed] = useState(false);
  const [isDeleting, setDeleting] = useState(false);

  async function deleteAccount() {
    setDeleting(true);
    setFailed(false);
    try {
      // Photos first: the database won't delete an account that still has any.
      const files = supabase.storage.from("photos");
      const photos = await check(files.list(myID, { limit: 1000 })) ?? [];
      if (photos.length > 0) {
        await check(supabase.from("profiles").update({ photo_path: null }).eq("id", myID));
        await check(files.remove(photos.map((photo) => `${myID}/${photo.name}`)));
      }
      await check(supabase.rpc("delete_account"));
    } catch {
      setFailed(true);
      setDeleting(false);
      return;
    }
    await supabase.auth.signOut({ scope: "local" }); // App then shows the sign-in page.
  }

  return (
    <Sheet title="Delete Account?" onClose={onClose} keepOpen={isDeleting}
      left={<button disabled={isDeleting} onClick={onClose}>Cancel</button>}>
      {failed && <p className="error" role="alert">Couldn't delete your account. Try again.</p>}
      <Section footer="Your profile, friends, recommendations, comments and reactions are deleted right away. This can't be undone.">
        <button className="row action destructive" disabled={isDeleting} onClick={deleteAccount}>
          {isDeleting ? "Deleting…" : "Delete Account"}
        </button>
      </Section>
    </Sheet>
  );
}

function EditProfile({ me, onClose }: { me: Person; onClose: () => void }) {
  const store = useStore();
  const [name, setName] = useState(me.name);
  const [username, setUsername] = useState(me.username);
  const [photo, setPhoto] = useState(me.photo_path && photoURL(me.photo_path));
  /// A new photo waiting to be uploaded.
  const [newPhoto, setNewPhoto] = useState<Blob | null>(null);
  const [problem, setProblem] = useState<string | null>(null);
  const [isSaving, setSaving] = useState(false);

  const cleaned = cleanUsername(username);
  const invalid = usernameProblem(cleaned);

  async function pick(file?: File) {
    if (!file) return;
    try {
      const small = await squareJPEG(file);
      setNewPhoto(small);
      setPhoto(URL.createObjectURL(small));
      setProblem(null);
    } catch {
      setProblem("Couldn't use that photo. Try a different one.");
    }
  }

  async function save() {
    setSaving(true);
    setProblem(null);
    const files = supabase.storage.from("photos");
    let path = photo ? me.photo_path : null;
    try {
      if (newPhoto) {
        path = `${me.id}/${crypto.randomUUID()}.jpg`;
        await check(files.upload(path, newPhoto, { contentType: "image/jpeg" }));
      }
      await check(supabase.from("profiles").update({ name: name.trim(), username: cleaned, photo_path: path }).eq("id", me.id));
    } catch (error) {
      if (newPhoto && path) files.remove([path]);
      setProblem(profileError(error, cleaned));
      setSaving(false);
      return;
    }
    if (me.photo_path && me.photo_path !== path) files.remove([me.photo_path]);
    await store.load();
    onClose();
  }

  return (
    <Sheet title="Edit Profile" onClose={onClose}
      keepOpen={name !== me.name || username !== me.username || newPhoto !== null || (!photo && !!me.photo_path)}
      left={<button onClick={onClose}>Cancel</button>}
      right={<button className="strong" disabled={!name.trim() || !!invalid || isSaving} onClick={save}>Save</button>}>
      {problem && <p className="error" role="alert">{problem}</p>}
      <Section>
        <label className="row photo">
          <Avatar name={name} src={photo} size={96} />
          <span className="link">{photo ? "Change Photo" : "Add Photo"}</span>
          <input type="file" accept="image/*" onChange={(e) => {
            pick(e.target.files?.[0]);
            e.target.value = ""; // So the same photo can be picked again after removing it.
          }} />
        </label>
        {photo && <button className="row action destructive" onClick={() => { setPhoto(null); setNewPhoto(null); }}>Remove Photo</button>}
      </Section>
      <Section footer={invalid ? <span className="destructive">{invalid}</span> : "People can find you by your username."}>
        <label className="row spread">Name
          <input autoComplete="name" maxLength={50} value={name} onChange={(e) => setName(e.target.value)} />
        </label>
        <label className="row spread">Username
          <input autoCapitalize="none" autoCorrect="off" spellCheck={false} value={username} onChange={(e) => setUsername(e.target.value)} />
        </label>
      </Section>
    </Sheet>
  );
}

/// Crops to a centered square and shrinks it. Redrawing also drops hidden details such as location.
async function squareJPEG(file: File, side = 256): Promise<Blob> {
  const image = await createImageBitmap(file);
  const canvas = Object.assign(document.createElement("canvas"), { width: side, height: side });
  const crop = Math.min(image.width, image.height);
  const context = canvas.getContext("2d")!;
  context.imageSmoothingQuality = "high";
  context.fillStyle = "#fff"; // JPEG has no transparency.
  context.fillRect(0, 0, side, side);
  context.drawImage(image, (image.width - crop) / 2, (image.height - crop) / 2, crop, crop, 0, 0, side, side);
  image.close();
  return new Promise((resolve, reject) =>
    canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error("No image"))), "image/jpeg", 0.8));
}
