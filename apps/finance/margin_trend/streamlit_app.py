"""Tendencia de ventas por mes - FINANCE (owner's rights).

The app owner role (the pipeline role STREAMLIT_CICD_DEV in the pilot) reads the data; viewers only need the app.
"""
import streamlit as st

st.set_page_config(page_title="Tendencia de ventas por mes", layout="wide")
conn = st.connection("snowflake")

ALL = "Todos"


@st.cache_data(ttl=600)
def load_sales():
    return conn.query("SELECT country, month, amount FROM DB_STREAMLIT.DEMO_DATA.SALES ORDER BY month")


st.title("Tendencia de ventas por mes")
sales = load_sales()
country = st.selectbox("País", [ALL] + sorted(sales["COUNTRY"].unique()))
view = sales if country == ALL else sales[sales["COUNTRY"] == country]

st.metric("Total de ventas", f"{view['AMOUNT'].sum():,.2f}")

st.subheader("Ventas por mes")
monthly = view.groupby("MONTH", as_index=False)["AMOUNT"].sum().sort_values("MONTH")
st.area_chart(monthly, x="MONTH", y="AMOUNT")
