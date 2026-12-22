---
title: Publications
permalink: /publications/
sectionid: publications
redirect_from: /docs/publications/
---

<div class="lead" markdown="1">

The OpenLISEM model is used in many studies worldwide. On this page you find an overview and a list of publications. We try to keep this updated, but be sure to check academic search tools for a more full list of works using OpenLISEM.
<img class="img-responsive" src="{{ "/assets/img/publications-map.png" | relative_url }}" alt="Equal Earth world map showing approximate OpenLISEM publication locations on a physical basemap.">

The current map shows the publications in the table below and uses the approximate coordinates recorded in the publications dataset. Orange markers cluster publications at the same or nearby locations, with numbers showing the publication count; they are not exact study sites.

</div>

{% assign pubs = site.data.publications | sort: "year" | reverse %}
<table class="table table-striped publications-table">
  <thead>
    <tr>
      <th>Year</th>
      <th>Publication</th>
    </tr>
  </thead>
  <tbody>
    {% for pub in pubs %}
    {% assign authors = pub.authors | strip %}
    {% assign title = pub.title | strip %}
    {% assign journal = pub.journal | strip %}
    {% assign doi = pub.doi | strip %}
    {% assign authors_end = authors | slice: -1 %}
    {% assign title_end = title | slice: -1 %}
    {% assign journal_end = journal | slice: -1 %}
    <tr>
      <td>{{ pub.year | strip }}</td>
      <td>{% if authors != "" %}{{ authors | escape }}{% if authors_end != "." %}.{% endif %} {% endif %}{{ title | escape }}{% if title_end != "." %}.{% endif %}{% if journal != "" %} {{ journal | escape }}{% if journal_end != "." %}.{% endif %}{% endif %}{% if doi != "" %} <a href="https://doi.org/{{ doi }}" target="_blank" rel="noopener">{{ doi }}</a>{% endif %}</td>
    </tr>
    {% endfor %}
  </tbody>
</table>
