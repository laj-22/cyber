---
title: Scripts
icon: fas fa-code
order: 5
---

Scripts and config files used in my posts. Each post links to the ones it uses.

{% assign files = site.static_files | where_exp: "f", "f.path contains '/assets/scripts/'" %}
{% if files.size > 0 %}
| File | Size |
|---|---|
{% for f in files %}| [{{ f.name }}]({{ f.path | relative_url }}) | {{ f.modified_time | date: "%Y-%m-%d" }} |
{% endfor %}
{% else %}
Nothing here yet.
{% endif %}
