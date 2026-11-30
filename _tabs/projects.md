---
title: Projects
icon: fas fa-diagram-project
order: 1
---

{%- assign groups = "" | split: "" -%}
{%- for post in site.posts -%}
  {%- assign g = post.project | default: post.title -%}
  {%- unless groups contains g -%}{%- assign groups = groups | push: g -%}{%- endunless -%}
{%- endfor -%}

{%- for w in (1..3) -%}
{%- for g in groups -%}
  {%- assign members = site.posts | where_exp: "p", "p.project == g" -%}
  {%- if members.size == 0 -%}{%- assign members = site.posts | where: "title", g -%}{%- endif -%}
  {%- assign best = 3 -%}
  {%- for p in members -%}{%- assign pw = p.weight | default: 3 -%}{%- if pw < best -%}{%- assign best = pw -%}{%- endif -%}{%- endfor -%}
  {%- if best == w %}

### {{ g }}
{% for tier in (1..3) %}{% for p in members %}{% assign pw = p.weight | default: 3 %}{% if pw == tier %}
- [{{ p.title }}]({{ p.url | relative_url }}){% if p.description %}: {{ p.description }}{% endif %} <small class="text-muted">{{ p.date | date: "%b %Y" }}</small>{% endif %}{% endfor %}{% endfor %}
  {%- endif -%}
{%- endfor -%}
{%- endfor %}
