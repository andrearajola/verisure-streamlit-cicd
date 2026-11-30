"""Mix de canales por región - COMERCIAL (owner's rights).

The app owner role reads the data; viewers only need the app.
"""
import streamlit as st

st.set_page_config(page_title="Mix de canales por región", layout="wide")
conn = st.connection("snowflake")


@st.cache_data(ttl=600)
def load_orders():
    return conn.query(
        "SELECT region, channel, orders, revenue FROM DB_STREAMLIT.DEMO_DATA.ORDERS ORDER BY region, channel"
    )


st.title("Mix de canales por región")
orders = load_orders()
all_regions = sorted(orders["REGION"].unique())
regions = st.multiselect("Región", all_regions, default=all_regions)
view = orders[orders["REGION"].isin(regions)]

st.bar_chart(view, x="CHANNEL", y="REVENUE", color="REGION")

by_channel = (
    view.groupby("CHANNEL", as_index=False)[["ORDERS", "REVENUE"]]
    .sum()
    .sort_values("REVENUE", ascending=False)
)
st.dataframe(by_channel, hide_index=True)
