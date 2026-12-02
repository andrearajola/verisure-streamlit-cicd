"""Peso de cada país en las ventas - FINANCE (owner's rights).

The app owner role (the pipeline role STREAMLIT_CICD_DEV in the pilot) reads the data; viewers only need the app.
"""
import streamlit as st

st.set_page_config(page_title="Peso de cada país en las ventas", layout="wide")
conn = st.connection("snowflake")


@st.cache_data(ttl=600)
def load_sales():
    return conn.query("SELECT country, month, amount FROM DB_STREAMLIT.DEMO_DATA.SALES ORDER BY month, country")


st.title("Peso de cada país en las ventas")
sales = load_sales()
months = sorted(sales["MONTH"].unique(), reverse=True)
month = st.selectbox("Mes", months)

share = (
    sales[sales["MONTH"] == month]
    .groupby("COUNTRY", as_index=False)["AMOUNT"].sum()
    .sort_values("AMOUNT", ascending=False)
)
total = share["AMOUNT"].sum()
share["PCT"] = (share["AMOUNT"] / total * 100).round(2) if total else 0.0

st.subheader("% de ventas por país")
st.bar_chart(share, x="COUNTRY", y="PCT")

st.subheader("Importe y % por país")
st.dataframe(
    share.rename(columns={"COUNTRY": "País", "AMOUNT": "Importe", "PCT": "%"}),
    hide_index=True,
    column_config={
        "Importe": st.column_config.NumberColumn(format="%.2f"),
        "%": st.column_config.NumberColumn(format="%.2f %%"),
    },
)
