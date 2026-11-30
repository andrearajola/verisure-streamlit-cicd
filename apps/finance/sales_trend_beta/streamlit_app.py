"""Evolución de ventas por país (beta) - FINANCE (owner's rights).

The app owner role (the pipeline role STREAMLIT_CICD_DEV in the pilot) reads the data; viewers only need the app.
"""
import streamlit as st

st.set_page_config(page_title="Evolución de ventas por país (beta)", layout="wide")
conn = st.connection("snowflake")


@st.cache_data(ttl=600)
def load_sales():
    return conn.query("SELECT country, month, amount FROM DB_STREAMLIT.DEMO_DATA.SALES ORDER BY country, month")


st.title("Evolución de ventas por país (beta)")
sales = load_sales()
all_countries = sorted(sales["COUNTRY"].unique())
countries = st.multiselect("País", all_countries, default=all_countries)
view = sales[sales["COUNTRY"].isin(countries)]

st.subheader("Ventas por mes")
st.line_chart(view, x="MONTH", y="AMOUNT", color="COUNTRY")

st.subheader("Total por país")
totals = (
    view.groupby("COUNTRY", as_index=False)["AMOUNT"].sum()
    .sort_values("AMOUNT", ascending=False)
)
st.dataframe(totals, hide_index=True)
