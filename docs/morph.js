// The hero: a drawing on its own for a moment, then its kanji written over it
// stroke by stroke, the way the app teaches it.
(function () {
  var NS = 'http://www.w3.org/2000/svg';
  var pictures = window.PICTURES;
  var keys = Object.keys(pictures);
  var big = document.getElementById('big');
  var story = document.getElementById('story');
  var picks = document.getElementById('picks');
  var current = keys[0];

  function add(svg, name, attributes) {
    var node = document.createElementNS(NS, name);
    for (var key in attributes) node.setAttribute(key, attributes[key]);
    svg.appendChild(node);
    return node;
  }

  function draw(kanji, wait) {
    var picture = pictures[kanji];
    var svg = document.createElementNS(NS, 'svg');
    svg.setAttribute('viewBox', '0 0 109 109');
    svg.setAttribute('aria-hidden', 'true');
    add(svg, 'rect', { width: 109, height: 109, fill: '#' + picture.bg });
    picture.shapes.forEach(function (s) {
      add(svg, 'path', s.f ? { d: s.d, fill: '#' + s.f } : {
        d: s.d, fill: 'none', stroke: '#' + s.s, 'stroke-width': s.w,
        'stroke-linecap': 'round', 'stroke-linejoin': 'round'
      });
    });
    if (wait !== undefined) {
      picture.strokes.forEach(function (d, i) {
        // Invisible until its turn: a round cap would leave a dot at the start.
        add(svg, 'path', {
          d: d, 'class': 'pen draw', pathLength: 1, 'stroke-opacity': 0,
          style: 'animation-delay:' + (wait + i * 0.3) + 's'
        });
      });
    }
    return svg;
  }

  function tell() {
    var lang = document.documentElement.lang.slice(0, 2);
    story.textContent = pictures[current].story[lang] || pictures[current].story.en;
  }

  function show(kanji, wait) {
    current = kanji;
    big.replaceChildren(draw(kanji, wait));
    big.setAttribute('aria-label', kanji);
    for (var i = 0; i < picks.children.length; i++) {
      picks.children[i].setAttribute('aria-pressed', String(keys[i] === kanji));
    }
    tell();
  }

  keys.forEach(function (kanji) {
    var button = document.createElement('button');
    button.type = 'button';
    button.setAttribute('aria-label', kanji);
    button.appendChild(draw(kanji));
    button.addEventListener('click', function () { show(kanji, 0.5); });
    picks.appendChild(button);
  });
  big.addEventListener('click', function () { show(current, 0.5); });
  document.addEventListener('langchange', tell);
  show(current, 1.2);
})();
