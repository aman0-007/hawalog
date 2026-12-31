{# The CPCB category for an AQI score. #}
{% macro aqi_category(score) %}
    case
        when {{ score }} is null then null
        when {{ score }} <= 50 then 'Good'
        when {{ score }} <= 100 then 'Satisfactory'
        when {{ score }} <= 200 then 'Moderate'
        when {{ score }} <= 300 then 'Poor'
        when {{ score }} <= 400 then 'Very poor'
        else 'Severe'
    end
{% endmacro %}

{# A short, readable key: "Pusa, Delhi - IITM" becomes "pusa-delhi-iitm". #}
{% macro station_id(station) %}
    trim(regexp_replace(lower({{ station }}), '[^a-z0-9]+', '-', 'g'), '-')
{% endmacro %}
