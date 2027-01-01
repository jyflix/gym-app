{{flutter_js}}
{{flutter_build_config}}

{
  const byId = (id) => document.getElementById(id);

  // Loading: the plate rolls along the bar as the parts come in.
  const wait = byId('wait');
  let goal = .06;
  let at = 0;
  const reach = (share) => (goal = Math.max(goal, share));
  const roll = () => {
    at += (goal - at) * .07;
    wait.style.setProperty('--p', at.toFixed(4));
    if (wait.isConnected) requestAnimationFrame(roll);
  };
  roll();
  const ready = () => {
    wait.classList.add('done');
    setTimeout(() => wait.remove(), 500);
  };
  const failed = (error) => {
    console.error(error);
    wait.lastElementChild.textContent = 'This browser could not start the app. Try another one.';
  };

  // Counts the engine while it comes in. It also gets its proper type, because
  // some hosts serve .wasm files as plain downloads, which browsers refuse.
  const load = window.fetch.bind(window);
  window.fetch = async (what, how) => {
    const answer = await load(what, how);
    const url = String(what?.url ?? what);
    if (!url.endsWith('.wasm') || !answer.ok || !answer.body) return answer;
    let bytes = 0;
    const counted = answer.body.pipeThrough(
      new TransformStream({
        transform(part, out) {
          bytes += part.byteLength;
          reach(.06 + .5 * Math.min(1, bytes / 5.5e6));
          out.enqueue(part);
        },
      }),
    );
    return new Response(counted, { headers: { 'content-type': 'application/wasm' } });
  };

  // The plates beside the phone. The big one behind it follows the role in the
  // app, also when it is changed in there.
  const plates = [...document.querySelectorAll('[data-role]')];
  const big = document.querySelector('.plate');
  const [name, weight] = big.querySelectorAll('textPath');
  const roots = { start: 'guest', member: 'member', desk: 'reception', trainer: 'trainer', nutrition: 'nutritionist', tech: 'technician', owner: 'owner' };
  let role;
  let turn = 0;
  const follow = () => {
    const [, root, asked] = location.hash.match(/^#\/(\w+)(?:\?role=(\w+))?/) ?? [];
    const next = plates.find((p) => p.dataset.role === (root === 'rack' ? asked : roots[root]));
    if (!next || next === role) return;
    role = next;
    for (const p of plates) p.setAttribute('aria-pressed', p === role);
    big.style.color = role.style.getPropertyValue('--fill');
    big.style.rotate = `${(turn += 360)}deg`;
    for (const t of big.querySelectorAll('text')) t.setAttribute('fill', role.style.getPropertyValue('--on'));
    name.textContent = role.dataset.name;
    weight.textContent = `${role.dataset.kg} KG`;
    // Long names shrink, or their ends would roll under the phone.
    name.style.fontSize = `${Math.min(92, 460 / role.dataset.name.length)}px`;
  };
  for (const p of plates) {
    p.addEventListener('click', () => {
      const to = `#/rack?role=${p.dataset.role}`;
      // The rack may have been rolled on since, and the app only hears of a
      // link that is new.
      location.hash = location.hash === to ? `${to}&again` : to;
      follow();
    });
  }
  follow();
  setInterval(follow, 300);

  addEventListener('flutter-first-frame', ready);
  _flutter.loader
    .load({
      onEntrypointLoaded: async (entry) => {
        try {
          reach(.8);
          const engine = await entry.initializeEngine({ hostElement: byId('app') });
          reach(.97);
          await engine.runApp();
          // In case the first frame is not announced.
          setTimeout(ready, 1500);
        } catch (error) {
          failed(error);
        }
      },
    })
    .catch(failed);
}
